//! Core language detection implementation

use crate::cache::Cache;
use crate::state::LANGUAGES;
use crate::types::{Config, Detection, DetectionRequest, Language, Result};
use std::collections::HashMap;
use std::path::Path;
use std::process::Command;
use tracing::{debug, error, info, warn};

pub struct Detector {
    config: Config,
    cache: Cache,
    initialized: bool,
}

impl Detector {
    pub fn new() -> Self {
        Self {
            config: Config::default(),
            cache: Cache::new(),
            initialized: false,
        }
    }
    
    pub fn init(&mut self) -> Result<()> {
        if self.initialized {
            return Ok(());
        }
        
        // Verify SherlockIO is available
        self.verify_sherlock_io()?;
        
        self.initialized = true;
        info!("Language detector initialized");
        Ok(())
    }
    
    pub fn with_config(mut self, config: Config) -> Self {
        self.config = config;
        self
    }
    
    pub fn detect(&self, request: DetectionRequest) -> Result<Detection> {
        if !self.initialized {
            return Err(crate::types::Error::Config("Detector not initialized".to_string()));
        }
        
        let path = &request.path;
        debug!("Starting detection for path: {:?}", path);
        
        // Set detecting status
        LANGUAGES::set_detecting(true)?;
        
        // Check cache first (unless force refresh)
        if !request.force_refresh {
            if let Ok(Some(cached)) = self.cache.get(path) {
                debug!("Using cached detection for: {:?}", path);
                LANGUAGES::set(cached.clone())?;
                return Ok(cached);
            }
        }
        
        // Perform detection
        let detection = self.detect_languages(path, request.config.as_ref())?;
        
        // Update global state
        LANGUAGES::set(detection.clone())?;
        
        // Cache the result
        if let Err(e) = self.cache.set(path, &detection) {
            warn!("Failed to cache detection result: {}", e);
        }
        
        info!("Detection completed for: {:?}", path);
        Ok(detection)
    }
    
    pub fn detect_sync(&self, path: impl AsRef<Path>) -> Result<Detection> {
        let request = DetectionRequest::new(path.as_ref());
        self.detect(request)
    }
    
    pub fn detect_with_config(&self, path: impl AsRef<Path>, config: Config) -> Result<Detection> {
        let request = DetectionRequest::new(path.as_ref()).with_config(config);
        self.detect(request)
    }
    
    fn detect_languages(&self, path: &Path, config: Option<&Config>) -> Result<Detection> {
        let config = config.unwrap_or(&self.config);
        
        if !path.exists() {
            return Err(crate::types::Error::InvalidPath {
                path: path.display().to_string(),
            });
        }
        
        // Build sherlock command
        let mut cmd = Command::new("sherlock");
        cmd.arg("--format").arg("json");
        cmd.arg("--min-percentage").arg(config.min_percentage.to_string());
        
        if config.include_hidden {
            cmd.arg("--include-hidden");
        }
        
        cmd.arg(path);
        
        debug!("Running command: {:?}", cmd);
        
        // Execute detection
        let output = cmd.output().map_err(|e| {
            error!("Failed to execute sherlock: {}", e);
            crate::types::Error::Detection(format!("SherlockIO execution failed: {}", e))
        })?;
        
        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            error!("Sherlock failed: {}", stderr);
            return Err(crate::types::Error::Detection(format!(
                "SherlockIO failed with status {}: {}",
                output.status, stderr
            )));
        }
        
        // Parse output
        let stdout = String::from_utf8_lossy(&output.stdout);
        self.parse_sherlock_output(&stdout, path)
    }
    
    fn parse_sherlock_output(&self, output: &str, path: &Path) -> Result<Detection> {
        debug!("Parsing sherlock output: {}", output);
        
        // SherlockIO outputs language detection results
        // We need to parse this and convert to our format
        let mut detection = Detection::new(path);
        
        // Try to parse as JSON first
        if let Ok(json_value) = serde_json::from_str::<serde_json::Value>(output) {
            self.parse_json_output(json_value, &mut detection)?;
        } else {
            // Fallback to text parsing
            self.parse_text_output(output, &mut detection)?;
        }
        
        Ok(detection)
    }
    
    fn parse_json_output(
        &self,
        json: serde_json::Value,
        detection: &mut Detection,
    ) -> Result<()> {
        if let Some(languages) = json.get("languages").and_then(|l| l.as_array()) {
            for lang_data in languages {
                if let (Some(name), Some(file_count), Some(percentage), Some(total_bytes)) = (
                    lang_data.get("name").and_then(|n| n.as_str()),
                    lang_data.get("file_count").and_then(|f| f.as_u64()),
                    lang_data.get("percentage").and_then(|p| p.as_f64()),
                    lang_data.get("total_bytes").and_then(|s| s.as_u64()),
                ) {
                    let language = Language::new(name)
                        .with_stats(file_count as u32, percentage, total_bytes);
                    
                    detection.add_language(language);
                }
            }
            
            // Get totals from summary if available
            if let Some(summary) = json.get("summary") {
                if let (Some(total_files), Some(total_bytes)) = (
                    summary.get("total_files").and_then(|f| f.as_u64()),
                    summary.get("total_bytes").and_then(|b| b.as_u64()),
                ) {
                    detection.set_totals(total_files as u32, total_bytes);
                }
            }
        }
        
        Ok(())
    }
    
    fn parse_text_output(&self, output: &str, detection: &mut Detection) -> Result<()> {
        // Parse text-based output from SherlockIO
        // This is a fallback method for when JSON isn't available
        
        let mut total_files = 0;
        let mut total_bytes = 0;
        let mut languages = HashMap::new();
        
        for line in output.lines() {
            // Skip header lines
            if line.starts_with("Language") || line.starts_with("──") || line.trim().is_empty() {
                continue;
            }
            
            // Parse language lines
            if let Some(parsed) = self.parse_language_line(line) {
                let (name, files, percentage, bytes) = parsed;
                let language = Language::new(name).with_stats(files, percentage, bytes);
                
                total_files += files;
                total_bytes += bytes;
                
                languages.insert(language.name.clone(), language);
            }
        }
        
        for (_, language) in languages {
            detection.add_language(language);
        }
        
        detection.set_totals(total_files, total_bytes);
        Ok(())
    }
    
    fn parse_language_line(&self, line: &str) -> Option<(String, u32, f64, u64)> {
        // Parse lines like: "Rust                 45       35.4%        1.2 MB"
        let parts: Vec<&str> = line.split_whitespace().collect();
        if parts.len() < 4 {
            return None;
        }
        
        let name = parts[0].to_string();
        let files = parts[1].parse::<u32>().ok()?;
        let percentage = parts[2].trim_end_matches('%').parse::<f64>().ok()?;
        
        // Parse size (handle KB, MB, GB)
        let size_str = parts[3];
        let bytes = self.parse_size_to_bytes(size_str).unwrap_or(0);
        
        Some((name, files, percentage, bytes))
    }
    
    fn parse_size_to_bytes(&self, size_str: &str) -> Option<u64> {
        let size_str = size_str.to_uppercase();
        let (number_part, unit) = if size_str.ends_with("GB") {
            (size_str.trim_end_matches("GB"), 1_073_741_824)
        } else if size_str.ends_with("MB") {
            (size_str.trim_end_matches("MB"), 1_048_576)
        } else if size_str.ends_with("KB") {
            (size_str.trim_end_matches("KB"), 1_024)
        } else if size_str.ends_with("B") {
            (size_str.trim_end_matches("B"), 1)
        } else {
            (size_str.as_str(), 1)
        };
        
        number_part.trim().parse::<f64>().ok()
            .map(|n| (n * unit as f64) as u64)
    }
    
    fn verify_sherlock_io(&self) -> Result<()> {
        let output = Command::new("sherlock")
            .arg("--version")
            .output()
            .map_err(|e| crate::types::Error::Detection(format!(
                "SherlockIO not found. Please install it: cargo install sherlock-io. Error: {}", e
            )))?;
        
        if !output.status.success() {
            return Err(crate::types::Error::Detection(
                "SherlockIO not working properly".to_string()
            ));
        }
        
        let version = String::from_utf8_lossy(&output.stdout);
        info!("SherlockIO version detected: {}", version.trim());
        Ok(())
    }
    
    pub fn clear_cache(&mut self) -> Result<()> {
        self.cache.clear()
    }
    
    pub fn get_config(&self) -> &Config {
        &self.config
    }
    
    pub fn update_config(&mut self, config: Config) {
        self.config = config;
    }
}

impl Default for Detector {
    fn default() -> Self {
        Self::new()
    }
}

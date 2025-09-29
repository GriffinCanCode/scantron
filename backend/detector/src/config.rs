//! Configuration management for the detector

use crate::types::{Config, Result};
use serde::{Deserialize, Serialize};
use std::fs;
use std::path::Path;
use tracing::info;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DetectorConfig {
    pub detection: Config,
    pub cache_ttl_minutes: u64,
    pub max_cache_entries: usize,
    pub sherlock_timeout_seconds: u64,
    pub concurrent_detections: usize,
}

impl Default for DetectorConfig {
    fn default() -> Self {
        Self {
            detection: Config::default(),
            cache_ttl_minutes: 60,
            max_cache_entries: 1000,
            sherlock_timeout_seconds: 300,
            concurrent_detections: 4,
        }
    }
}

impl DetectorConfig {
    pub fn load_from_file(path: &Path) -> Result<Self> {
        if !path.exists() {
            info!("Config file not found, using defaults: {:?}", path);
            return Ok(Self::default());
        }
        
        let content = fs::read_to_string(path)?;
        let config: Self = serde_json::from_str(&content)?;
        
        info!("Loaded detector config from: {:?}", path);
        Ok(config)
    }
    
    pub fn save_to_file(&self, path: &Path) -> Result<()> {
        let content = serde_json::to_string_pretty(self)?;
        fs::write(path, content)?;
        
        info!("Saved detector config to: {:?}", path);
        Ok(())
    }
    
    pub fn merge_with(&mut self, other: &Config) {
        // Merge detection config
        if other.min_percentage != self.detection.min_percentage {
            self.detection.min_percentage = other.min_percentage;
        }
        if other.max_depth != self.detection.max_depth {
            self.detection.max_depth = other.max_depth;
        }
        if other.include_hidden != self.detection.include_hidden {
            self.detection.include_hidden = other.include_hidden;
        }
        if other.cache_enabled != self.detection.cache_enabled {
            self.detection.cache_enabled = other.cache_enabled;
        }
        if other.cache_ttl_seconds != self.detection.cache_ttl_seconds {
            self.detection.cache_ttl_seconds = other.cache_ttl_seconds;
        }
        
        // Merge excluded directories (append unique ones)
        for excluded_dir in &other.excluded_dirs {
            if !self.detection.excluded_dirs.contains(excluded_dir) {
                self.detection.excluded_dirs.push(excluded_dir.clone());
            }
        }
        
        // Merge excluded files (append unique ones)
        for excluded_file in &other.excluded_files {
            if !self.detection.excluded_files.contains(excluded_file) {
                self.detection.excluded_files.push(excluded_file.clone());
            }
        }
    }
    
    pub fn validate(&self) -> Result<()> {
        if self.detection.min_percentage < 0.0 || self.detection.min_percentage > 100.0 {
            return Err(crate::types::Error::Config(
                "min_percentage must be between 0.0 and 100.0".to_string()
            ));
        }
        
        if self.detection.max_depth == 0 {
            return Err(crate::types::Error::Config(
                "max_depth must be greater than 0".to_string()
            ));
        }
        
        if self.cache_ttl_minutes == 0 {
            return Err(crate::types::Error::Config(
                "cache_ttl_minutes must be greater than 0".to_string()
            ));
        }
        
        if self.max_cache_entries == 0 {
            return Err(crate::types::Error::Config(
                "max_cache_entries must be greater than 0".to_string()
            ));
        }
        
        if self.sherlock_timeout_seconds == 0 {
            return Err(crate::types::Error::Config(
                "sherlock_timeout_seconds must be greater than 0".to_string()
            ));
        }
        
        if self.concurrent_detections == 0 {
            return Err(crate::types::Error::Config(
                "concurrent_detections must be greater than 0".to_string()
            ));
        }
        
        Ok(())
    }
}

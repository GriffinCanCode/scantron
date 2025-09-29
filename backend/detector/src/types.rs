//! Type definitions for language detection

use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::path::PathBuf;
use thiserror::Error;

pub type Result<T> = std::result::Result<T, Error>;

#[derive(Error, Debug)]
pub enum Error {
    #[error("Detection failed: {0}")]
    Detection(String),
    
    #[error("IO error: {0}")]
    Io(#[from] std::io::Error),
    
    #[error("Serialization error: {0}")]
    Serde(#[from] serde_json::Error),
    
    #[error("Lock error")]
    LockError,
    
    #[error("Invalid path: {path}")]
    InvalidPath { path: String },
    
    #[error("Configuration error: {0}")]
    Config(String),
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Language {
    pub name: String,
    pub files: u32,
    pub percentage: f64,
    pub bytes: u64,
    pub extensions: Vec<String>,
}

impl Language {
    pub fn new(name: impl Into<String>) -> Self {
        Self {
            name: name.into(),
            files: 0,
            percentage: 0.0,
            bytes: 0,
            extensions: Vec::new(),
        }
    }
    
    pub fn with_stats(mut self, files: u32, percentage: f64, bytes: u64) -> Self {
        self.files = files;
        self.percentage = percentage;
        self.bytes = bytes;
        self
    }
    
    pub fn add_extension(&mut self, ext: impl Into<String>) {
        let ext = ext.into();
        if !self.extensions.contains(&ext) {
            self.extensions.push(ext);
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Detection {
    pub path: PathBuf,
    pub languages: HashMap<String, Language>,
    pub total_files: u32,
    pub total_bytes: u64,
    pub primary_language: Option<String>,
    pub confidence: f64,
    pub timestamp: u64,
}

impl Detection {
    pub fn new(path: impl Into<PathBuf>) -> Self {
        Self {
            path: path.into(),
            languages: HashMap::new(),
            total_files: 0,
            total_bytes: 0,
            primary_language: None,
            confidence: 0.0,
            timestamp: std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .unwrap_or_default()
                .as_secs(),
        }
    }
    
    pub fn add_language(&mut self, language: Language) {
        self.languages.insert(language.name.clone(), language);
        self.update_primary();
    }
    
    pub fn set_totals(&mut self, files: u32, bytes: u64) {
        self.total_files = files;
        self.total_bytes = bytes;
    }
    
    fn update_primary(&mut self) {
        if let Some((name, _)) = self.languages
            .iter()
            .max_by(|a, b| a.1.percentage.partial_cmp(&b.1.percentage).unwrap_or(std::cmp::Ordering::Equal))
        {
            self.primary_language = Some(name.clone());
            self.confidence = self.languages[name].percentage / 100.0;
        }
    }
    
    pub fn get_sorted_languages(&self) -> Vec<&Language> {
        let mut langs: Vec<&Language> = self.languages.values().collect();
        langs.sort_by(|a, b| b.percentage.partial_cmp(&a.percentage).unwrap_or(std::cmp::Ordering::Equal));
        langs
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Config {
    pub min_percentage: f64,
    pub max_depth: usize,
    pub include_hidden: bool,
    pub cache_enabled: bool,
    pub cache_ttl_seconds: u64,
    pub excluded_dirs: Vec<String>,
    pub excluded_files: Vec<String>,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            min_percentage: 1.0,
            max_depth: 100,
            include_hidden: false,
            cache_enabled: true,
            cache_ttl_seconds: 3600, // 1 hour
            excluded_dirs: vec![
                "node_modules".to_string(),
                ".git".to_string(),
                "target".to_string(),
                "dist".to_string(),
                "build".to_string(),
                ".vscode".to_string(),
                ".idea".to_string(),
            ],
            excluded_files: vec![
                "package-lock.json".to_string(),
                "yarn.lock".to_string(),
                "Cargo.lock".to_string(),
                ".DS_Store".to_string(),
            ],
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DetectionRequest {
    pub path: PathBuf,
    pub config: Option<Config>,
    pub force_refresh: bool,
}

impl DetectionRequest {
    pub fn new(path: impl Into<PathBuf>) -> Self {
        Self {
            path: path.into(),
            config: None,
            force_refresh: false,
        }
    }
    
    pub fn with_config(mut self, config: Config) -> Self {
        self.config = Some(config);
        self
    }
    
    pub fn force_refresh(mut self) -> Self {
        self.force_refresh = true;
        self
    }
}

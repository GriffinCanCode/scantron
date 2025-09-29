//! Integration tests for the language detector

use detector::{
    types::{Config, DetectionRequest, Language, Result},
    Detector, LANGUAGES
};
use std::fs;
use tempfile::TempDir;

fn create_test_project() -> Result<TempDir> {
    let temp_dir = TempDir::new()?;
    
    // Create Rust files
    fs::write(
        temp_dir.path().join("main.rs"),
        r#"
fn main() {
    println!("Hello, world!");
    let x = 42;
    let y = x * 2;
    println!("Result: {}", y);
}
"#,
    )?;
    
    fs::write(
        temp_dir.path().join("lib.rs"),
        r#"
pub mod utils;
pub mod types;

pub struct Calculator {
    value: i32,
}

impl Calculator {
    pub fn new() -> Self {
        Self { value: 0 }
    }
    
    pub fn add(&mut self, n: i32) {
        self.value += n;
    }
    
    pub fn get(&self) -> i32 {
        self.value
    }
}
"#,
    )?;
    
    // Create JavaScript files
    fs::write(
        temp_dir.path().join("app.js"),
        r#"
const express = require('express');
const app = express();

app.get('/', (req, res) => {
    res.json({ message: 'Hello World!' });
});

app.listen(3000, () => {
    console.log('Server running on port 3000');
});
"#,
    )?;
    
    // Create Python file
    fs::write(
        temp_dir.path().join("utils.py"),
        r#"
def fibonacci(n):
    if n <= 1:
        return n
    return fibonacci(n-1) + fibonacci(n-2)

class DataProcessor:
    def __init__(self):
        self.data = []
    
    def add_item(self, item):
        self.data.append(item)
    
    def process(self):
        return [item.upper() for item in self.data]
"#,
    )?;
    
    // Create configuration files
    fs::write(
        temp_dir.path().join("package.json"),
        r#"{
  "name": "test-project",
  "version": "1.0.0",
  "dependencies": {
    "express": "^4.18.0"
  }
}"#,
    )?;
    
    fs::write(
        temp_dir.path().join("Cargo.toml"),
        r#"[package]
name = "test-project"
version = "0.1.0"
edition = "2021"

[dependencies]
serde = "1.0"
"#,
    )?;
    
    Ok(temp_dir)
}

#[test]
fn test_detector_creation() {
    let detector = Detector::new();
    assert_eq!(detector.get_config().min_percentage, 1.0);
}

#[test]
fn test_detector_with_custom_config() {
    let config = Config {
        min_percentage: 5.0,
        max_depth: 50,
        include_hidden: true,
        cache_enabled: false,
        cache_ttl_seconds: 1800,
        excluded_dirs: vec!["test".to_string()],
        excluded_files: vec!["temp.txt".to_string()],
    };
    
    let detector = Detector::new().with_config(config.clone());
    assert_eq!(detector.get_config().min_percentage, 5.0);
    assert_eq!(detector.get_config().max_depth, 50);
    assert_eq!(detector.get_config().include_hidden, true);
}

#[test]
fn test_language_creation() {
    let lang = Language::new("Rust")
        .with_stats(10, 45.5, 1024);
    
    assert_eq!(lang.name, "Rust");
    assert_eq!(lang.files, 10);
    assert_eq!(lang.percentage, 45.5);
    assert_eq!(lang.bytes, 1024);
}

#[test]
fn test_language_extensions() {
    let mut lang = Language::new("Rust");
    lang.add_extension("rs");
    lang.add_extension("toml");
    lang.add_extension("rs"); // Duplicate should be ignored
    
    assert_eq!(lang.extensions.len(), 2);
    assert!(lang.extensions.contains(&"rs".to_string()));
    assert!(lang.extensions.contains(&"toml".to_string()));
}

#[test]
fn test_detection_creation() {
    let temp_dir = TempDir::new().unwrap();
    let mut detection = detector::types::Detection::new(temp_dir.path());
    
    let rust_lang = Language::new("Rust").with_stats(5, 60.0, 2048);
    let js_lang = Language::new("JavaScript").with_stats(3, 40.0, 1024);
    
    detection.add_language(rust_lang);
    detection.add_language(js_lang);
    detection.set_totals(8, 3072);
    
    assert_eq!(detection.total_files, 8);
    assert_eq!(detection.total_bytes, 3072);
    assert_eq!(detection.primary_language, Some("Rust".to_string()));
    assert_eq!(detection.languages.len(), 2);
    
    let sorted = detection.get_sorted_languages();
    assert_eq!(sorted[0].name, "Rust");
    assert_eq!(sorted[1].name, "JavaScript");
}

#[test]
fn test_detection_request_creation() {
    let temp_dir = TempDir::new().unwrap();
    let config = Config::default();
    
    let request = DetectionRequest::new(temp_dir.path())
        .with_config(config)
        .force_refresh();
    
    assert_eq!(request.path, temp_dir.path());
    assert!(request.config.is_some());
    assert!(request.force_refresh);
}

#[test]
fn test_languages_global_state() -> Result<()> {
    // Clear any existing state
    LANGUAGES::clear()?;
    
    // Check initial state
    assert_eq!(LANGUAGES::primary()?, None);
    assert_eq!(LANGUAGES::list()?.len(), 0);
    assert!(!LANGUAGES::is_detecting()?);
    
    // Create and set a detection
    let temp_dir = TempDir::new().unwrap();
    let mut detection = detector::types::Detection::new(temp_dir.path());
    
    let rust_lang = Language::new("Rust").with_stats(5, 70.0, 2048);
    detection.add_language(rust_lang);
    
    LANGUAGES::set(detection)?;
    
    // Check updated state
    assert_eq!(LANGUAGES::primary()?, Some("Rust".to_string()));
    assert_eq!(LANGUAGES::list()?.len(), 1);
    assert_eq!(LANGUAGES::percentage("Rust")?, 70.0);
    assert_eq!(LANGUAGES::percentage("JavaScript")?, 0.0);
    
    // Test detecting status
    LANGUAGES::set_detecting(true)?;
    assert!(LANGUAGES::is_detecting()?);
    
    LANGUAGES::set_detecting(false)?;
    assert!(!LANGUAGES::is_detecting()?);
    
    // Clear state
    LANGUAGES::clear()?;
    assert_eq!(LANGUAGES::primary()?, None);
    
    Ok(())
}

#[test]
fn test_config_validation() {
    let mut config = Config::default();
    
    // Valid config should pass
    assert!(detector::config::DetectorConfig::default().validate().is_ok());
    
    // Invalid min_percentage
    config.min_percentage = -1.0;
    let invalid_config = detector::config::DetectorConfig {
        detection: config.clone(),
        ..Default::default()
    };
    assert!(invalid_config.validate().is_err());
    
    config.min_percentage = 101.0;
    let invalid_config = detector::config::DetectorConfig {
        detection: config.clone(),
        ..Default::default()
    };
    assert!(invalid_config.validate().is_err());
    
    // Reset and test max_depth
    config = Config::default();
    config.max_depth = 0;
    let invalid_config = detector::config::DetectorConfig {
        detection: config,
        ..Default::default()
    };
    assert!(invalid_config.validate().is_err());
}

#[test]
fn test_cache_operations() -> Result<()> {
    let cache = detector::cache::Cache::new();
    let temp_dir = TempDir::new().unwrap();
    
    // Test cache miss
    assert!(cache.get(temp_dir.path())?.is_none());
    
    // Create and cache a detection
    let detection = detector::types::Detection::new(temp_dir.path());
    cache.set(temp_dir.path(), &detection)?;
    
    // Test cache hit
    let cached = cache.get(temp_dir.path())?;
    assert!(cached.is_some());
    assert_eq!(cached.unwrap().path, temp_dir.path());
    
    // Test cache stats
    let stats = cache.stats()?;
    assert_eq!(stats.total_entries, 1);
    assert_eq!(stats.active_entries, 1);
    
    // Test cache removal
    assert!(cache.remove(temp_dir.path())?);
    assert!(!cache.remove(temp_dir.path())?); // Second removal should return false
    
    // Test cache clear
    cache.set(temp_dir.path(), &detection)?;
    assert_eq!(cache.size()?, 1);
    cache.clear()?;
    assert_eq!(cache.size()?, 0);
    
    Ok(())
}

// Note: The following test would require SherlockIO to be installed
// and is marked as ignored to avoid CI failures
#[test]
#[ignore]
fn test_full_detection_integration() -> Result<()> {
    let temp_dir = create_test_project()?;
    
    // Initialize detector
    detector::init()?;
    
    let request = DetectionRequest::new(temp_dir.path());
    let detector = detector::detector()?;
    let detection = detector.detect(request)?;
    
    // Should detect multiple languages
    assert!(detection.languages.len() > 0);
    assert!(detection.total_files > 0);
    assert!(detection.primary_language.is_some());
    
    // Check global state was updated
    assert_eq!(LANGUAGES::primary()?, detection.primary_language);
    assert!(LANGUAGES::list()?.len() > 0);
    
    Ok(())
}

#[cfg(test)]
mod ffi_tests {
    use super::*;
    use std::ffi::{CStr, CString};
    
    #[test]
    fn test_ffi_init() {
        let result = detector::ffi::detector_init();
        assert_eq!(result, 0);
    }
    
    #[test]
    fn test_ffi_version() {
        let version_ptr = detector::ffi::detector_version();
        assert!(!version_ptr.is_null());
        
        let version = unsafe { CStr::from_ptr(version_ptr) }.to_string_lossy();
        assert!(version.starts_with("0.1."));
    }
    
    #[test]
    fn test_ffi_clear() {
        let result = detector::ffi::detector_clear();
        assert_eq!(result, 0);
    }
    
    #[test]
    fn test_ffi_detect_invalid_path() {
        let result = detector::ffi::detector_detect(std::ptr::null());
        assert_ne!(result, 0); // Should fail with null path
    }
    
    #[test]
    fn test_ffi_string_functions() {
        // Test with empty state
        detector::ffi::detector_clear();
        
        let primary = detector::ffi::detector_get_primary_language();
        assert!(primary.is_null()); // No primary language when empty
        
        let count = detector::ffi::detector_get_language_count();
        assert_eq!(count, 0);
        
        let name = detector::ffi::detector_get_language_name(0);
        assert!(name.is_null()); // No languages when empty
    }
}

// Benchmark tests
#[cfg(feature = "bench")]
mod bench_tests {
    use super::*;
    use criterion::{criterion_group, criterion_main, Criterion};
    
    fn bench_language_creation(c: &mut Criterion) {
        c.bench_function("language_creation", |b| {
            b.iter(|| {
                Language::new("Rust").with_stats(100, 45.5, 1024000)
            });
        });
    }
    
    fn bench_detection_creation(c: &mut Criterion) {
        let temp_dir = TempDir::new().unwrap();
        
        c.bench_function("detection_creation", |b| {
            b.iter(|| {
                detector::types::Detection::new(temp_dir.path())
            });
        });
    }
    
    fn bench_cache_operations(c: &mut Criterion) {
        let cache = detector::cache::Cache::new();
        let temp_dir = TempDir::new().unwrap();
        let detection = detector::types::Detection::new(temp_dir.path());
        
        c.bench_function("cache_set", |b| {
            b.iter(|| {
                cache.set(temp_dir.path(), &detection).unwrap();
            });
        });
        
        cache.set(temp_dir.path(), &detection).unwrap();
        
        c.bench_function("cache_get", |b| {
            b.iter(|| {
                cache.get(temp_dir.path()).unwrap();
            });
        });
    }
    
    criterion_group!(benches, bench_language_creation, bench_detection_creation, bench_cache_operations);
    criterion_main!(benches);
}

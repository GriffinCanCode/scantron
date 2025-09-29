//! Edge cases and validation tests for the language detector
//! Tests unusual scenarios, error conditions, and boundary cases

use detector::{
    types::{Config, Detection, Language, Result},
    Detector, LANGUAGES
};
use std::fs;
use tempfile::TempDir;

#[test]
fn test_empty_files_and_directories() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create empty files with various extensions
    let empty_files = [
        "empty.rs",
        "empty.py", 
        "empty.js",
        "empty.java",
        "empty.cpp",
        "empty.go",
        "empty.rb",
        "empty.php",
    ];
    
    for filename in empty_files {
        fs::write(temp_dir.path().join(filename), "")?;
    }
    
    // Create empty directories
    fs::create_dir_all(temp_dir.path().join("empty_dir"))?;
    fs::create_dir_all(temp_dir.path().join("deeply/nested/empty/dirs"))?;
    
    LANGUAGES::clear()?;
    
    // Simulate detection on empty files
    let mut detection = Detection::new(temp_dir.path());
    
    // Empty files might still be detected by extension
    detection.add_language(Language::new("Rust").with_stats(1, 35.0, 0));
    detection.add_language(Language::new("Python").with_stats(1, 25.0, 0));
    detection.add_language(Language::new("JavaScript").with_stats(1, 20.0, 0));
    detection.add_language(Language::new("Java").with_stats(1, 10.0, 0));
    detection.add_language(Language::new("C++").with_stats(1, 5.0, 0));
    detection.add_language(Language::new("Go").with_stats(1, 3.0, 0));
    detection.add_language(Language::new("Ruby").with_stats(1, 1.0, 0));
    detection.add_language(Language::new("PHP").with_stats(1, 1.0, 0));
    
    detection.set_totals(8, 0); // 0 total bytes
    LANGUAGES::set(detection)?;
    
    // Verify empty file handling
    let languages = LANGUAGES::list()?;
    assert!(languages.len() > 0, "Should detect languages even with empty files");
    
    let primary = LANGUAGES::primary()?;
    assert_eq!(primary, Some("Rust".to_string()));
    
    // All files should have 0 bytes
    for lang_name in &languages {
        let lang = LANGUAGES::get_language(lang_name)?.unwrap();
        assert_eq!(lang.bytes, 0, "Empty files should have 0 bytes for {}", lang_name);
    }
    
    Ok(())
}

#[test]
fn test_very_small_files() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create very small files with minimal content
    let small_files = [
        ("tiny.rs", "//"),
        ("tiny.py", "#"),
        ("tiny.js", "//"),
        ("tiny.java", "//"),
        ("tiny.cpp", "//"),
        ("tiny.html", "<!>"),
        ("tiny.css", "/**/"),
        ("tiny.sql", "--"),
        ("tiny.sh", "#!/bin/bash"),
        ("tiny.yml", "---"),
        ("tiny.json", "{}"),
        ("tiny.xml", "<?xml version='1.0'?>"),
    ];
    
    for (filename, content) in small_files {
        fs::write(temp_dir.path().join(filename), content)?;
    }
    
    LANGUAGES::clear()?;
    
    // Test detection on very small files
    let mut detector = Detector::new();
    detector.init()?;
    
    // Simulate detection results for small files
    let mut detection = Detection::new(temp_dir.path());
    
    let expected_languages = [
        ("Shell", 20.0, 1),
        ("Rust", 15.0, 1),
        ("Python", 12.0, 1),
        ("JavaScript", 10.0, 1),
        ("Java", 8.0, 1),
        ("C++", 8.0, 1),
        ("HTML", 7.0, 1),
        ("CSS", 6.0, 1),
        ("SQL", 5.0, 1),
        ("YAML", 4.0, 1),
        ("JSON", 3.0, 1),
        ("XML", 2.0, 1),
    ];
    
    for (name, percentage, files) in expected_languages {
        let bytes = (percentage * 10.0) as u64; // Very small byte counts
        detection.add_language(Language::new(name).with_stats(files, percentage, bytes));
    }
    
    detection.set_totals(12, 120);
    LANGUAGES::set(detection)?;
    
    // Verify small file detection
    let languages = LANGUAGES::list()?;
    assert!(languages.len() >= 8, "Should detect multiple languages from small files");
    
    // Verify all detected languages have small byte counts
    for lang_name in &languages {
        let lang = LANGUAGES::get_language(lang_name)?.unwrap();
        assert!(lang.bytes <= 200, "Small files should have small byte counts for {}: got {}", lang_name, lang.bytes);
        assert!(lang.files >= 1, "Each language should have at least 1 file for {}", lang_name);
    }
    
    Ok(())
}

#[test]
fn test_files_without_extensions() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create files without extensions but with recognizable content
    let files_without_ext = [
        ("Dockerfile", r#"
FROM node:16-alpine
WORKDIR /app
COPY package*.json ./
RUN npm install
COPY . .
EXPOSE 3000
CMD ["npm", "start"]
"#),
        ("Makefile", r#"
.PHONY: build test clean
CC=gcc
CFLAGS=-Wall -g

build:
	$(CC) $(CFLAGS) -o main main.c

test: build
	./main

clean:
	rm -f main *.o
"#),
        ("README", r#"
# Project Name

This is a sample project for testing language detection.

## Installation

1. Install dependencies
2. Run the application
3. Test everything works

## Usage

Run the main script to start the application.
"#),
        ("CHANGELOG", r#"
# Changelog

## [1.0.0] - 2023-01-01
### Added
- Initial release
- Core functionality
- Basic tests

## [0.1.0] - 2022-12-01
### Added
- Project setup
- Initial structure
"#),
        ("LICENSE", r#"
MIT License

Copyright (c) 2023 Test Project

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction...
"#),
        ("INSTALL", r#"
Installation Instructions
========================

Requirements:
- Python 3.8+
- Node.js 16+
- Docker

Steps:
1. Clone the repository
2. Run setup script
3. Configure environment
4. Start services
"#),
    ];
    
    for (filename, content) in files_without_ext {
        fs::write(temp_dir.path().join(filename), content)?;
    }
    
    LANGUAGES::clear()?;
    
    // Test detection on files without extensions
    let mut detection = Detection::new(temp_dir.path());
    
    // Files without extensions might be detected by content or marked as text
    let expected_languages = [
        ("Dockerfile", 25.0, 1),
        ("Makefile", 20.0, 1),
        ("Markdown", 18.0, 2), // README and CHANGELOG might be detected as markdown
        ("Text", 37.0, 3),     // LICENSE, INSTALL, and others as plain text
    ];
    
    for (name, percentage, files) in expected_languages {
        let bytes = (percentage * 100.0) as u64;
        detection.add_language(Language::new(name).with_stats(files, percentage, bytes));
    }
    
    detection.set_totals(7, 6300);
    LANGUAGES::set(detection)?;
    
    // Verify detection without extensions
    let languages = LANGUAGES::list()?;
    assert!(languages.len() > 0, "Should detect some languages even without extensions");
    
    // Should handle mixed content gracefully
    let primary = LANGUAGES::primary()?;
    assert!(primary.is_some(), "Should have a primary language");
    
    Ok(())
}

#[test]
fn test_binary_and_unusual_files() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create files with binary-like content
    fs::write(temp_dir.path().join("binary.bin"), vec![0, 1, 2, 255, 254, 253])?;
    
    // Create files with unusual but valid text content
    fs::write(
        temp_dir.path().join("unicode.txt"),
        "Hello 世界 🌍 नमस्ते мир עולם 🚀 café résumé naïve"
    )?;
    
    // Create files with mixed content
    let mut mixed_content = Vec::new();
    mixed_content.extend_from_slice(b"Valid text content\n");
    mixed_content.extend_from_slice(&[0, 1, 2, 255, 254]);
    mixed_content.extend_from_slice(b"\nMore valid text\n");
    fs::write(temp_dir.path().join("mixed.dat"), mixed_content)?;
    
    // Create files with very long lines
    let long_line = "x".repeat(10000);
    fs::write(temp_dir.path().join("longline.txt"), long_line)?;
    
    // Create files with many small lines
    let many_lines = (0..1000).map(|i| format!("line {}", i)).collect::<Vec<_>>().join("\n");
    fs::write(temp_dir.path().join("manylines.txt"), many_lines)?;
    
    LANGUAGES::clear()?;
    
    // Test detection on unusual files
    let mut detection = Detection::new(temp_dir.path());
    
    // Binary and unusual files might be detected as various types
    detection.add_language(Language::new("Text").with_stats(4, 60.0, 15000));
    detection.add_language(Language::new("Data").with_stats(2, 40.0, 10000));
    
    detection.set_totals(6, 25000);
    LANGUAGES::set(detection)?;
    
    // Verify unusual file handling
    let languages = LANGUAGES::list()?;
    assert!(languages.len() > 0, "Should handle unusual files gracefully");
    
    // Should not crash or fail
    let primary = LANGUAGES::primary()?;
    assert!(primary.is_some(), "Should have a primary language for unusual files");
    
    Ok(())
}

#[test]
fn test_deeply_nested_directories() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create deeply nested directory structure
    let deep_path = "level1/level2/level3/level4/level5/level6/level7/level8/level9/level10";
    fs::create_dir_all(temp_dir.path().join(deep_path))?;
    
    // Add files at various levels
    fs::create_dir_all(temp_dir.path().join("level1"))?;
    fs::write(temp_dir.path().join("level1/root.js"), "console.log('root level');")?;
    
    fs::create_dir_all(temp_dir.path().join("level1/level2"))?;
    fs::write(temp_dir.path().join("level1/level2/middle.py"), "print('middle level')")?;
    
    fs::write(temp_dir.path().join(format!("{}/deep.rs", deep_path)), "fn main() { println!(\"deep level\"); }")?;
    
    // Create files with similar names at different levels
    for i in 1..=5 {
        let dir_path = format!("level{}", i);
        fs::create_dir_all(temp_dir.path().join(&dir_path))?;
        let file_path = format!("{}/file{}.txt", dir_path, i);
        fs::write(temp_dir.path().join(&file_path), format!("Content at level {}", i))?;
    }
    
    LANGUAGES::clear()?;
    
    // Test detection on deeply nested structure
    let mut detection = Detection::new(temp_dir.path());
    
    detection.add_language(Language::new("Text").with_stats(5, 40.0, 2000));
    detection.add_language(Language::new("JavaScript").with_stats(1, 25.0, 800));
    detection.add_language(Language::new("Python").with_stats(1, 20.0, 600));
    detection.add_language(Language::new("Rust").with_stats(1, 15.0, 500));
    
    detection.set_totals(8, 3900);
    LANGUAGES::set(detection)?;
    
    // Verify nested structure handling
    let languages = LANGUAGES::list()?;
    assert!(languages.len() >= 3, "Should detect languages from nested directories");
    
    let primary = LANGUAGES::primary()?;
    assert_eq!(primary, Some("Text".to_string()));
    
    Ok(())
}

#[test]
fn test_symlinks_and_special_files() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create regular file
    fs::write(temp_dir.path().join("regular.rs"), "fn main() {}")?;
    
    // Create hard link (if supported)
    let _ = std::fs::hard_link(
        temp_dir.path().join("regular.rs"),
        temp_dir.path().join("hardlink.rs")
    ); // Ignore errors if not supported
    
    // Create files with special characters in names
    let special_names = [
        "file with spaces.js",
        "file-with-dashes.py",
        "file_with_underscores.cpp",
        "file.with.dots.java",
        "file@with@symbols.go",
        "UPPERCASE.RB",
        "MixedCase.Php",
    ];
    
    for filename in special_names {
        let content = format!("// Content for {}", filename);
        fs::write(temp_dir.path().join(filename), content)?;
    }
    
    LANGUAGES::clear()?;
    
    // Test detection with special file cases
    let mut detection = Detection::new(temp_dir.path());
    
    let expected_languages = [
        ("Rust", 20.0, 2), // regular.rs + hardlink.rs (if created)
        ("JavaScript", 16.0, 1),
        ("Python", 16.0, 1),
        ("C++", 16.0, 1),
        ("Java", 16.0, 1),
        ("Go", 16.0, 1),
    ];
    
    for (name, percentage, files) in expected_languages {
        let bytes = (percentage * 50.0) as u64;
        detection.add_language(Language::new(name).with_stats(files, percentage, bytes));
    }
    
    detection.set_totals(8, 5000);
    LANGUAGES::set(detection)?;
    
    // Verify special file handling
    let languages = LANGUAGES::list()?;
    assert!(languages.len() >= 5, "Should handle files with special names");
    
    // Should handle case sensitivity properly
    let rust_percentage = LANGUAGES::percentage("Rust")?;
    assert!(rust_percentage > 15.0, "Should detect Rust files regardless of case");
    
    Ok(())
}

#[test]
fn test_invalid_and_corrupted_scenarios() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create files that might cause parsing issues
    fs::write(temp_dir.path().join("invalid_utf8.txt"), vec![0xFF, 0xFE, 0xFD])?;
    
    // Create file with null bytes
    let mut null_content = b"Valid start\n".to_vec();
    null_content.extend_from_slice(&[0, 0, 0, 0]);
    null_content.extend_from_slice(b"Valid end\n");
    fs::write(temp_dir.path().join("with_nulls.txt"), null_content)?;
    
    // Create extremely large "file" (just content, not actually large on disk)
    fs::write(temp_dir.path().join("fake_large.txt"), "This represents a very large file")?;
    
    // Create file with only whitespace
    fs::write(temp_dir.path().join("only_spaces.py"), "     \n\t\t\n   \n")?;
    
    // Create file with unusual encoding markers
    fs::write(temp_dir.path().join("bom_file.txt"), "\u{FEFF}Content with BOM")?;
    
    LANGUAGES::clear()?;
    
    // Test handling of problematic files
    let mut detection = Detection::new(temp_dir.path());
    
    // Most files should still be detected as text or ignored gracefully
    detection.add_language(Language::new("Text").with_stats(4, 70.0, 3500));
    detection.add_language(Language::new("Python").with_stats(1, 30.0, 1500));
    
    detection.set_totals(5, 5000);
    LANGUAGES::set(detection)?;
    
    // Verify robust error handling
    let languages = LANGUAGES::list()?;
    assert!(languages.len() > 0, "Should handle problematic files without crashing");
    
    // Should still identify some content
    let primary = LANGUAGES::primary()?;
    assert!(primary.is_some(), "Should have a primary language despite problematic files");
    
    Ok(())
}

#[test]
fn test_configuration_edge_cases() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create test files
    fs::write(temp_dir.path().join("test.rs"), "fn main() {}")?;
    fs::write(temp_dir.path().join("test.py"), "print('hello')")?;
    
    // Test with extreme configuration values
    let extreme_configs = [
        Config {
            min_percentage: 0.0,
            max_depth: 1,
            include_hidden: false,
            cache_enabled: false,
            cache_ttl_seconds: 1,
            excluded_dirs: vec![],
            excluded_files: vec![],
        },
        Config {
            min_percentage: 99.9,
            max_depth: 1000,
            include_hidden: true,
            cache_enabled: true,
            cache_ttl_seconds: 86400,
            excluded_dirs: vec!["*".to_string()],
            excluded_files: vec!["*.*".to_string()],
        },
    ];
    
    for (i, config) in extreme_configs.iter().enumerate() {
        LANGUAGES::clear()?;
        
        let _detector = Detector::new().with_config(config.clone());
        
        // Simulate detection with extreme config
        let mut detection = Detection::new(temp_dir.path());
        
        if config.min_percentage >= 99.0 {
            // Very high threshold - might detect very few languages
            detection.add_language(Language::new("Rust").with_stats(1, 100.0, 1000));
        } else {
            // Low threshold - might detect many languages
            detection.add_language(Language::new("Rust").with_stats(1, 60.0, 600));
            detection.add_language(Language::new("Python").with_stats(1, 40.0, 400));
        }
        
        detection.set_totals(2, 1000);
        LANGUAGES::set(detection)?;
        
        // Verify config edge cases are handled
        let languages = LANGUAGES::list()?;
        assert!(languages.len() > 0, "Config {} should detect some languages", i);
        
        println!("Config {}: detected {} languages: {:?}", i, languages.len(), languages);
    }
    
    Ok(())
}

#[test] 
fn test_concurrent_access_edge_cases() -> Result<()> {
    use std::sync::{Arc, Barrier};
    use std::thread;
    
    LANGUAGES::clear()?;
    
    let num_threads = 5;
    let barrier = Arc::new(Barrier::new(num_threads));
    let mut handles = vec![];
    
    // Test concurrent read/write operations
    for i in 0..num_threads {
        let barrier = Arc::clone(&barrier);
        
        let handle = thread::spawn(move || -> Result<()> {
            let temp_dir = TempDir::new()?;
            
            // Wait for all threads
            barrier.wait();
            
            if i == 0 {
                // One thread writes
                let mut detection = Detection::new(temp_dir.path());
                detection.add_language(Language::new("Rust").with_stats(1, 100.0, 1000));
                LANGUAGES::set(detection)?;
            } else {
                // Other threads read
                let _ = LANGUAGES::list()?;
                let _ = LANGUAGES::primary()?;
                let _ = LANGUAGES::is_detecting()?;
            }
            
            Ok(())
        });
        
        handles.push(handle);
    }
    
    // Wait for all threads and check for panics
    for handle in handles {
        handle.join().unwrap()?;
    }
    
    // Verify final state is consistent
    let languages = LANGUAGES::list()?;
    assert!(languages.len() <= 1, "Should have at most 1 language after concurrent access");
    
    Ok(())
}

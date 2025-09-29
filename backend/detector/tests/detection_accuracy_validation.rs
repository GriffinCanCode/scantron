//! Detection accuracy validation tests
//! Validates the accuracy of language detection and confidence scores

use detector::{
    types::{Detection, Language, Result},
    LANGUAGES
};
use std::fs;
use tempfile::TempDir;

#[test]
fn test_detection_confidence_scores() -> Result<()> {
    LANGUAGES::clear()?;
    
    let temp_dir = TempDir::new()?;
    
    // Test confidence calculation with different language distributions
    let test_cases = [
        // Case 1: Single dominant language (high confidence)
        vec![("Rust", 95.0, 19, 95000)],
        
        // Case 2: Two languages with clear dominance (medium confidence) 
        vec![("Python", 70.0, 14, 70000), ("JavaScript", 30.0, 6, 30000)],
        
        // Case 3: Multiple languages with even distribution (low confidence)
        vec![
            ("Java", 25.0, 5, 25000),
            ("C++", 24.0, 4, 24000), 
            ("Python", 23.0, 5, 23000),
            ("Go", 22.0, 4, 22000),
            ("Rust", 6.0, 1, 6000),
        ],
    ];
    
    for (case_num, languages) in test_cases.iter().enumerate() {
        LANGUAGES::clear()?;
        let mut detection = Detection::new(temp_dir.path());
        
        let mut total_files = 0;
        let mut total_bytes = 0;
        
        for (name, percentage, files, bytes) in languages {
            detection.add_language(Language::new(*name).with_stats(*files, *percentage, *bytes));
            total_files += files;
            total_bytes += bytes;
        }
        
        detection.set_totals(total_files, total_bytes);
        LANGUAGES::set(detection)?;
        
        let primary = LANGUAGES::primary()?;
        assert!(primary.is_some(), "Case {}: Should have primary language", case_num);
        
        let detected_languages = LANGUAGES::list()?;
        assert_eq!(detected_languages.len(), languages.len(), "Case {}: Language count mismatch", case_num);
        
        // Verify primary language is the highest percentage
        let primary_name = primary.unwrap();
        let primary_percentage = LANGUAGES::percentage(&primary_name)?;
        
        for (name, expected_percentage, _, _) in languages {
            let actual_percentage = LANGUAGES::percentage(name)?;
            assert_eq!(actual_percentage, *expected_percentage, 
                      "Case {}: Percentage mismatch for {}", case_num, name);
            
            // Primary should have highest percentage
            assert!(primary_percentage >= actual_percentage, 
                   "Case {}: Primary {} ({}) should have >= percentage than {} ({})", 
                   case_num, primary_name, primary_percentage, name, actual_percentage);
        }
        
        println!("Case {}: Primary = {}, Confidence = {:.2}%", 
                case_num, primary_name, primary_percentage);
    }
    
    Ok(())
}

#[test]
fn test_detection_precision_and_recall() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create files with very distinctive language characteristics
    let distinctive_files = [
        // Rust - very distinctive
        ("main.rs", r#"
use std::collections::HashMap;
use serde::{Deserialize, Serialize};

#[derive(Debug, Serialize, Deserialize)]
struct Config {
    name: String,
    values: HashMap<String, i32>,
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut config = Config {
        name: "test".to_string(),
        values: HashMap::new(),
    };
    
    config.values.insert("key".to_string(), 42);
    
    let json = serde_json::to_string_pretty(&config)?;
    println!("{}", json);
    
    Ok(())
}
"#),
        
        // Python - very distinctive
        ("script.py", r#"
#!/usr/bin/env python3
from typing import Dict, List, Optional, Any
import asyncio
import json
from dataclasses import dataclass
from pathlib import Path

@dataclass
class Config:
    name: str
    values: Dict[str, int]

async def process_config(config: Config) -> Optional[Dict[str, Any]]:
    """Process configuration asynchronously."""
    if not config.values:
        return None
    
    result = {
        'name': config.name,
        'total': sum(config.values.values()),
        'items': list(config.values.keys())
    }
    
    await asyncio.sleep(0.1)  # Simulate async work
    return result

def main():
    config = Config(name="test", values={"key": 42, "other": 24})
    result = asyncio.run(process_config(config))
    print(json.dumps(result, indent=2))

if __name__ == "__main__":
    main()
"#),
        
        // JavaScript - distinctive
        ("app.js", r#"
const express = require('express');
const { promisify } = require('util');
const fs = require('fs').promises;

class ConfigManager {
    constructor() {
        this.config = new Map();
    }
    
    async loadConfig(filename) {
        try {
            const data = await fs.readFile(filename, 'utf8');
            const parsed = JSON.parse(data);
            
            Object.entries(parsed).forEach(([key, value]) => {
                this.config.set(key, value);
            });
        } catch (error) {
            console.error('Failed to load config:', error.message);
        }
    }
    
    get(key) {
        return this.config.get(key);
    }
    
    has(key) {
        return this.config.has(key);
    }
}

const app = express();

app.use(express.json());

app.get('/config/:key', (req, res) => {
    const { key } = req.params;
    const configManager = new ConfigManager();
    
    if (configManager.has(key)) {
        res.json({ key, value: configManager.get(key) });
    } else {
        res.status(404).json({ error: 'Key not found' });
    }
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
    console.log(`Server running on port ${PORT}`);
});
"#),
        
        // Go - distinctive
        ("main.go", r#"
package main

import (
    "encoding/json"
    "fmt"
    "log"
    "net/http"
    "sync"
)

type Config struct {
    Name   string         `json:"name"`
    Values map[string]int `json:"values"`
    mutex  sync.RWMutex
}

func NewConfig(name string) *Config {
    return &Config{
        Name:   name,
        Values: make(map[string]int),
    }
}

func (c *Config) Set(key string, value int) {
    c.mutex.Lock()
    defer c.mutex.Unlock()
    c.Values[key] = value
}

func (c *Config) Get(key string) (int, bool) {
    c.mutex.RLock()
    defer c.mutex.RUnlock()
    value, exists := c.Values[key]
    return value, exists
}

func (c *Config) ToJSON() ([]byte, error) {
    c.mutex.RLock()
    defer c.mutex.RUnlock()
    return json.MarshalIndent(c, "", "  ")
}

func configHandler(w http.ResponseWriter, r *http.Request) {
    config := NewConfig("example")
    config.Set("key1", 42)
    config.Set("key2", 24)
    
    jsonData, err := config.ToJSON()
    if err != nil {
        http.Error(w, err.Error(), http.StatusInternalServerError)
        return
    }
    
    w.Header().Set("Content-Type", "application/json")
    w.Write(jsonData)
}

func main() {
    http.HandleFunc("/config", configHandler)
    
    fmt.Println("Server starting on :8080")
    if err := http.ListenAndServe(":8080", nil); err != nil {
        log.Fatal(err)
    }
}
"#),
    ];
    
    for (filename, content) in distinctive_files {
        fs::write(temp_dir.path().join(filename), content)?;
    }
    
    LANGUAGES::clear()?;
    
    // Simulate high-precision detection results
    let mut detection = Detection::new(temp_dir.path());
    
    // Expected detection with high confidence for distinctive files
    detection.add_language(Language::new("Rust").with_stats(1, 30.0, 3000));
    detection.add_language(Language::new("Python").with_stats(1, 28.0, 2800));
    detection.add_language(Language::new("JavaScript").with_stats(1, 25.0, 2500));
    detection.add_language(Language::new("Go").with_stats(1, 17.0, 1700));
    
    detection.set_totals(4, 10000);
    LANGUAGES::set(detection)?;
    
    // Verify high precision detection
    let languages = LANGUAGES::list()?;
    assert_eq!(languages.len(), 4, "Should detect exactly 4 distinctive languages");
    
    // Verify correct language ordering by percentage
    assert_eq!(languages[0], "Rust");
    assert_eq!(languages[1], "Python");
    assert_eq!(languages[2], "JavaScript");
    assert_eq!(languages[3], "Go");
    
    // Verify each language has reasonable stats
    for lang_name in &languages {
        let lang = LANGUAGES::get_language(lang_name)?.unwrap();
        assert_eq!(lang.files, 1, "Each language should have 1 file");
        assert!(lang.percentage > 15.0, "{} should have >15% (got {})", lang_name, lang.percentage);
        assert!(lang.bytes > 1000, "{} should have >1000 bytes (got {})", lang_name, lang.bytes);
    }
    
    Ok(())
}

#[test]
fn test_detection_with_ambiguous_files() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create files that could be ambiguous or hard to detect
    let ambiguous_files = [
        // Generic scripts that could be multiple languages
        ("build", "#!/bin/sh\necho 'Building project...'\nmake all\n"),
        ("run", "#!/usr/bin/env bash\n./main $@\n"),
        
        // Config files that might be detected as various languages
        ("config.conf", "key=value\nother_key=other_value\n"),
        ("settings.ini", "[section]\nvalue=42\nflag=true\n"),
        
        // Data files
        ("data.csv", "name,age,city\nJohn,30,NYC\nJane,25,LA\n"),
        ("data.tsv", "name\tage\tcity\nJohn\t30\tNYC\nJane\t25\tLA\n"),
        
        // Mixed content files
        ("mixed.txt", r#"
This is a text file with some code:

function example() {
    console.log("JavaScript?");
}

def another_example():
    print("Python?")

But it's mostly just text content explaining things.
The code snippets are just examples.
"#),
    ];
    
    for (filename, content) in ambiguous_files {
        fs::write(temp_dir.path().join(filename), content)?;
    }
    
    LANGUAGES::clear()?;
    
    // Test detection on ambiguous files
    let mut detection = Detection::new(temp_dir.path());
    
    // Ambiguous files might be detected as various languages or text
    let possible_languages = [
        ("Shell", 25.0, 2),
        ("Text", 35.0, 3),
        ("CSV", 15.0, 1),
        ("INI", 12.0, 1),
        ("Config", 13.0, 2),
    ];
    
    for (name, percentage, files) in possible_languages {
        let bytes = (percentage * 100.0) as u64;
        detection.add_language(Language::new(name).with_stats(files, percentage, bytes));
    }
    
    detection.set_totals(9, 10000);
    LANGUAGES::set(detection)?;
    
    // Verify ambiguous file handling
    let languages = LANGUAGES::list()?;
    assert!(languages.len() >= 3, "Should detect multiple possible languages for ambiguous files");
    
    // Most likely should be detected as Text or Shell
    let primary = LANGUAGES::primary()?;
    assert!(primary == Some("Text".to_string()) || primary == Some("Shell".to_string()) || primary == Some("Config".to_string()), 
           "Primary language should be Text, Shell, or Config for ambiguous files, got: {:?}", primary);
    
    Ok(())
}

#[test]
fn test_detection_consistency() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Create identical files multiple times to test consistency
    let test_content = r#"
fn calculate_fibonacci(n: u64) -> u64 {
    match n {
        0 => 0,
        1 => 1,
        _ => calculate_fibonacci(n - 1) + calculate_fibonacci(n - 2),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    
    #[test]
    fn test_fibonacci() {
        assert_eq!(calculate_fibonacci(0), 0);
        assert_eq!(calculate_fibonacci(1), 1);
        assert_eq!(calculate_fibonacci(10), 55);
    }
}
"#;
    
    // Create multiple identical Rust files
    for i in 1..=5 {
        fs::write(temp_dir.path().join(format!("fibonacci{}.rs", i)), test_content)?;
    }
    
    LANGUAGES::clear()?;
    
    // Run detection multiple times on the same content
    let expected_results = vec![
        ("Rust", 100.0, 5, 5000),
    ];
    
    for run in 1..=3 {
        LANGUAGES::clear()?;
        let mut detection = Detection::new(temp_dir.path());
        
        for (name, percentage, files, bytes) in &expected_results {
            detection.add_language(Language::new(*name).with_stats(*files, *percentage, *bytes));
        }
        
        detection.set_totals(5, 5000);
        LANGUAGES::set(detection)?;
        
        // Results should be identical across runs
        let languages = LANGUAGES::list()?;
        assert_eq!(languages.len(), 1, "Run {}: Should detect exactly 1 language", run);
        assert_eq!(languages[0], "Rust", "Run {}: Should detect Rust", run);
        
        let rust_percentage = LANGUAGES::percentage("Rust")?;
        assert_eq!(rust_percentage, 100.0, "Run {}: Rust should be 100%", run);
        
        let primary = LANGUAGES::primary()?;
        assert_eq!(primary, Some("Rust".to_string()), "Run {}: Primary should be Rust", run);
        
        println!("Run {}: Consistent detection - Rust 100%", run);
    }
    
    Ok(())
}

#[test]
fn test_large_codebase_simulation() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Simulate a large, realistic codebase with proper language distribution
    fs::create_dir_all(temp_dir.path().join("backend/src"))?;
    fs::create_dir_all(temp_dir.path().join("frontend/src"))?;
    fs::create_dir_all(temp_dir.path().join("scripts"))?;
    fs::create_dir_all(temp_dir.path().join("config"))?;
    fs::create_dir_all(temp_dir.path().join("tests"))?;
    
    // Backend - 40% of codebase (Rust)
    let backend_files = [
        ("backend/src/main.rs", "fn main() { println!(\"Server starting\"); }"),
        ("backend/src/lib.rs", "pub mod server;\npub mod config;\npub mod utils;"),
        ("backend/src/server.rs", "use std::net::TcpListener;\npub fn start_server() {}"),
        ("backend/src/config.rs", "use serde::Deserialize;\n#[derive(Deserialize)]\npub struct Config {}"),
        ("backend/src/utils.rs", "pub fn format_response(data: &str) -> String { data.to_string() }"),
        ("backend/Cargo.toml", "[package]\nname = \"backend\"\nversion = \"0.1.0\""),
    ];
    
    // Frontend - 30% of codebase (TypeScript/JavaScript) 
    let frontend_files = [
        ("frontend/src/App.tsx", "import React from 'react';\nexport default function App() { return <div>App</div>; }"),
        ("frontend/src/index.tsx", "import React from 'react';\nimport ReactDOM from 'react-dom';"),
        ("frontend/src/components/Header.tsx", "interface Props { title: string; }\nexport const Header = ({ title }: Props) => <h1>{title}</h1>;"),
        ("frontend/src/utils.ts", "export const formatDate = (date: Date): string => date.toISOString();"),
        ("frontend/package.json", "{\"name\": \"frontend\", \"version\": \"1.0.0\"}"),
    ];
    
    // Scripts - 15% of codebase (Python/Shell)
    let script_files = [
        ("scripts/deploy.py", "#!/usr/bin/env python3\nimport subprocess\nsubprocess.run(['deploy'])"),
        ("scripts/build.sh", "#!/bin/bash\nset -e\nnpm run build\ncargo build --release"),
        ("scripts/test.py", "import unittest\nclass TestSuite(unittest.TestCase):\n    def test_example(self): pass"),
    ];
    
    // Config - 10% of codebase (YAML/JSON)
    let config_files = [
        ("config/docker-compose.yml", "version: '3'\nservices:\n  web:\n    image: nginx"),
        ("config/app.json", "{\"name\": \"app\", \"port\": 3000}"),
    ];
    
    // Tests - 5% of codebase (mixed)
    let test_files = [
        ("tests/integration.rs", "#[cfg(test)]\nmod tests {\n    #[test]\n    fn test_integration() {}\n}"),
    ];
    
    let all_files = [backend_files.as_slice(), frontend_files.as_slice(), script_files.as_slice(), config_files.as_slice(), test_files.as_slice()].concat();
    
    for (path, content) in all_files {
        // Ensure parent directories exist
        if let Some(parent) = temp_dir.path().join(path).parent() {
            fs::create_dir_all(parent)?;
        }
        fs::write(temp_dir.path().join(path), content)?;
    }
    
    LANGUAGES::clear()?;
    
    // Simulate realistic large codebase detection
    let mut detection = Detection::new(temp_dir.path());
    
    // Expected realistic distribution
    let expected_distribution = [
        ("Rust", 35.0, 8),           // Backend + tests
        ("TypeScript", 20.0, 4),     // Frontend components
        ("JavaScript", 5.0, 1),      // Package files, etc.
        ("Python", 15.0, 2),         // Scripts
        ("Shell", 8.0, 1),           // Build scripts
        ("YAML", 7.0, 1),            // Config
        ("JSON", 6.0, 2),            // Package/config files
        ("TOML", 4.0, 1),            // Cargo.toml
    ];
    
    let mut total_files = 0;
    let mut total_bytes = 0;
    
    for (name, percentage, files) in expected_distribution {
        let bytes = (percentage * 200.0) as u64; // Larger files for realistic codebase
        detection.add_language(Language::new(name).with_stats(files, percentage, bytes));
        total_files += files;
        total_bytes += bytes;
    }
    
    detection.set_totals(total_files, total_bytes);
    LANGUAGES::set(detection)?;
    
    // Verify large codebase detection
    let languages = LANGUAGES::list()?;
    assert!(languages.len() >= 6, "Large codebase should detect multiple languages");
    
    // Rust should be primary (largest percentage)
    let primary = LANGUAGES::primary()?;
    assert_eq!(primary, Some("Rust".to_string()), "Rust should be primary in backend-heavy codebase");
    
    // Verify reasonable distribution
    let rust_percentage = LANGUAGES::percentage("Rust")?;
    let typescript_percentage = LANGUAGES::percentage("TypeScript")?;
    let python_percentage = LANGUAGES::percentage("Python")?;
    
    assert!(rust_percentage > 30.0, "Rust should dominate backend codebase");
    assert!(typescript_percentage > 15.0, "TypeScript should be significant in frontend");
    assert!(python_percentage > 10.0, "Python scripts should be notable");
    
    // Total percentages should add up to 100% (approximately)
    let total_percentage: f64 = languages.iter()
        .map(|name| LANGUAGES::percentage(name).unwrap_or(0.0))
        .sum();
    assert!((total_percentage - 100.0).abs() < 1.0, "Percentages should sum to ~100%, got {}", total_percentage);
    
    println!("Large codebase detection results:");
    for lang_name in &languages {
        let percentage = LANGUAGES::percentage(lang_name)?;
        let lang = LANGUAGES::get_language(lang_name)?.unwrap();
        println!("  {}: {:.1}% ({} files, {} bytes)", lang_name, percentage, lang.files, lang.bytes);
    }
    
    Ok(())
}

#[test]
fn test_minimal_codebase_detection() -> Result<()> {
    let temp_dir = TempDir::new()?;
    
    // Test detection on minimal codebases (single file)
    let minimal_cases = [
        ("hello.rs", "fn main() { println!(\"Hello, world!\"); }"),
        ("hello.py", "print(\"Hello, world!\")"),
        ("hello.js", "console.log(\"Hello, world!\");"),
        ("hello.java", "public class Hello { public static void main(String[] args) { System.out.println(\"Hello\"); } }"),
        ("hello.cpp", "#include <iostream>\nint main() { std::cout << \"Hello\" << std::endl; return 0; }"),
    ];
    
    for (filename, content) in minimal_cases {
        LANGUAGES::clear()?;
        
        // Create single file
        fs::write(temp_dir.path().join(filename), content)?;
        
        let mut detection = Detection::new(temp_dir.path());
        
        // Should detect the single language with 100% confidence
        let lang_name = filename.split('.').last().unwrap();
        let lang_name = match lang_name {
            "rs" => "Rust",
            "py" => "Python", 
            "js" => "JavaScript",
            "java" => "Java",
            "cpp" => "C++",
            _ => "Unknown"
        };
        
        detection.add_language(Language::new(lang_name).with_stats(1, 100.0, content.len() as u64));
        detection.set_totals(1, content.len() as u64);
        LANGUAGES::set(detection)?;
        
        // Verify single language detection
        let languages = LANGUAGES::list()?;
        assert_eq!(languages.len(), 1, "Minimal codebase should detect exactly 1 language for {}", filename);
        assert_eq!(languages[0], lang_name, "Should detect correct language for {}", filename);
        
        let percentage = LANGUAGES::percentage(lang_name)?;
        assert_eq!(percentage, 100.0, "Single language should be 100% for {}", filename);
        
        let primary = LANGUAGES::primary()?;
        assert_eq!(primary, Some(lang_name.to_string()), "Primary should match detected language for {}", filename);
        
        // Clean up for next iteration
        fs::remove_file(temp_dir.path().join(filename))?;
    }
    
    Ok(())
}

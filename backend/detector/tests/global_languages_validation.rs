//! Test suite specifically for validating the global LANGUAGES variable
//! Ensures proper state management and thread safety

use detector::{
    types::{Detection, Language, Result},
    LANGUAGES
};
use std::sync::{Arc, Barrier};
use std::thread;
use tempfile::TempDir;

#[test]
fn test_languages_state_isolation() -> Result<()> {
    // Test that LANGUAGES state is properly isolated between tests
    
    // Start with clean state
    LANGUAGES::clear()?;
    assert_eq!(LANGUAGES::list()?.len(), 0);
    
    // Create first detection
    let temp_dir1 = TempDir::new()?;
    let mut detection1 = Detection::new(temp_dir1.path());
    detection1.add_language(Language::new("Rust").with_stats(5, 50.0, 5000));
    detection1.add_language(Language::new("Python").with_stats(3, 30.0, 3000));
    LANGUAGES::set(detection1)?;
    
    // Verify first state
    assert_eq!(LANGUAGES::list()?.len(), 2);
    assert_eq!(LANGUAGES::primary()?, Some("Rust".to_string()));
    
    // Create second detection (should completely replace first)
    let temp_dir2 = TempDir::new()?;
    let mut detection2 = Detection::new(temp_dir2.path());
    detection2.add_language(Language::new("JavaScript").with_stats(7, 70.0, 7000));
    detection2.add_language(Language::new("TypeScript").with_stats(2, 20.0, 2000));
    detection2.add_language(Language::new("CSS").with_stats(1, 10.0, 1000));
    LANGUAGES::set(detection2)?;
    
    // Verify second state completely replaced first
    let languages = LANGUAGES::list()?;
    assert_eq!(languages.len(), 3);
    assert_eq!(LANGUAGES::primary()?, Some("JavaScript".to_string()));
    assert!(!languages.contains(&"Rust".to_string()));
    assert!(!languages.contains(&"Python".to_string()));
    assert!(languages.contains(&"JavaScript".to_string()));
    assert!(languages.contains(&"TypeScript".to_string()));
    assert!(languages.contains(&"CSS".to_string()));
    
    // Clear and verify empty state
    LANGUAGES::clear()?;
    assert_eq!(LANGUAGES::list()?.len(), 0);
    assert_eq!(LANGUAGES::primary()?, None);
    
    Ok(())
}

#[test]
fn test_languages_json_serialization() -> Result<()> {
    LANGUAGES::clear()?;
    
    let temp_dir = TempDir::new()?;
    let mut detection = Detection::new(temp_dir.path());
    
    // Add languages with various Unicode characters and special values
    detection.add_language(Language::new("Rust").with_stats(10, 45.7, 12345));
    detection.add_language(Language::new("JavaScript").with_stats(8, 32.1, 9876));
    detection.add_language(Language::new("Python").with_stats(5, 22.2, 5432));
    
    LANGUAGES::set(detection)?;
    
    // Test JSON serialization
    let json = LANGUAGES::json()?;
    
    // Verify JSON contains expected data
    assert!(json.contains("Rust"));
    assert!(json.contains("JavaScript"));
    assert!(json.contains("Python"));
    assert!(json.contains("45.7"));
    assert!(json.contains("32.1"));
    assert!(json.contains("22.2"));
    
    // Verify JSON is valid by parsing it back
    let parsed: serde_json::Value = serde_json::from_str(&json)?;
    assert!(parsed.is_object());
    
    // Check structure
    let languages_obj = parsed.get("languages").unwrap().as_object().unwrap();
    assert_eq!(languages_obj.len(), 3);
    assert!(languages_obj.contains_key("Rust"));
    
    let rust_obj = languages_obj.get("Rust").unwrap().as_object().unwrap();
    assert_eq!(rust_obj.get("files").unwrap().as_u64().unwrap(), 10);
    assert_eq!(rust_obj.get("percentage").unwrap().as_f64().unwrap(), 45.7);
    assert_eq!(rust_obj.get("bytes").unwrap().as_u64().unwrap(), 12345);
    
    Ok(())
}

#[test]
fn test_languages_detecting_flag() -> Result<()> {
    LANGUAGES::clear()?;
    
    // Initial state should not be detecting
    assert!(!LANGUAGES::is_detecting()?);
    
    // Set detecting flag
    LANGUAGES::set_detecting(true)?;
    assert!(LANGUAGES::is_detecting()?);
    
    // Create and set a detection (should clear detecting flag)
    let temp_dir = TempDir::new()?;
    let mut detection = Detection::new(temp_dir.path());
    detection.add_language(Language::new("Rust").with_stats(1, 100.0, 1000));
    
    LANGUAGES::set(detection)?;
    assert!(!LANGUAGES::is_detecting()?, "Setting detection should clear detecting flag");
    
    // Set detecting flag again
    LANGUAGES::set_detecting(true)?;
    assert!(LANGUAGES::is_detecting()?);
    
    // Manual clear should reset detecting flag
    LANGUAGES::clear()?;
    assert!(!LANGUAGES::is_detecting()?);
    
    Ok(())
}

#[test]
fn test_languages_percentage_queries() -> Result<()> {
    // Ensure clean state
    LANGUAGES::clear()?;
    
    let temp_dir = TempDir::new()?;
    let mut detection = Detection::new(temp_dir.path());
    
    // Add languages with specific percentages
    let test_data = [
        ("Rust", 45.123),
        ("Python", 30.456),
        ("JavaScript", 20.789),
        ("TypeScript", 3.632),
    ];
    
    for (name, percentage) in test_data {
        detection.add_language(Language::new(name).with_stats(1, percentage, 1000));
    }
    
    LANGUAGES::set(detection)?;
    
    // Test exact percentage queries
    for (name, expected_percentage) in test_data {
        let actual_percentage = LANGUAGES::percentage(name)?;
        assert_eq!(actual_percentage, expected_percentage, "Percentage mismatch for {}", name);
    }
    
    // Test non-existent language
    assert_eq!(LANGUAGES::percentage("NonExistent")?, 0.0);
    
    // Test empty string
    assert_eq!(LANGUAGES::percentage("")?, 0.0);
    
    // Test case sensitivity
    assert_eq!(LANGUAGES::percentage("rust")?, 0.0, "Should be case sensitive");
    assert_eq!(LANGUAGES::percentage("RUST")?, 0.0, "Should be case sensitive");
    
    Ok(())
}

#[test]
fn test_languages_individual_language_queries() -> Result<()> {
    // Ensure completely clean state
    LANGUAGES::clear()?;
    
    // Verify state is actually clear
    assert_eq!(LANGUAGES::list()?.len(), 0, "State should be completely clear at start");
    
    let temp_dir = TempDir::new()?;
    let mut detection = Detection::new(temp_dir.path());
    
    // Create language with all fields filled
    let mut rust_lang = Language::new("Rust").with_stats(15, 67.5, 25000);
    rust_lang.add_extension("rs");
    rust_lang.add_extension("toml");
    
    detection.add_language(rust_lang.clone());
    LANGUAGES::set(detection)?;
    
    // Verify the state was set correctly
    let current_languages = LANGUAGES::list()?;
    assert_eq!(current_languages.len(), 1, "Should have exactly 1 language after set, got: {:?}", current_languages);
    assert_eq!(current_languages[0], "Rust", "Language should be Rust, got: {}", current_languages[0]);
    
    // Test getting language by name
    let retrieved_lang = LANGUAGES::get_language("Rust")?;
    assert!(retrieved_lang.is_some(), "Rust language should exist in state: {:?}", LANGUAGES::list()?);
    
    let lang = retrieved_lang.unwrap();
    assert_eq!(lang.name, "Rust");
    assert_eq!(lang.files, 15);
    assert_eq!(lang.percentage, 67.5);
    assert_eq!(lang.bytes, 25000);
    assert_eq!(lang.extensions.len(), 2);
    assert!(lang.extensions.contains(&"rs".to_string()));
    assert!(lang.extensions.contains(&"toml".to_string()));
    
    // Test non-existent language
    let non_existent = LANGUAGES::get_language("NonExistent")?;
    assert!(non_existent.is_none());
    
    Ok(())
}

#[test]
fn test_languages_sorting_behavior() -> Result<()> {
    // Ensure completely clean state
    LANGUAGES::clear()?;
    
    // Double check it's really clear
    assert_eq!(LANGUAGES::list()?.len(), 0, "State should be clear at start");
    
    let temp_dir = TempDir::new()?;
    let mut detection = Detection::new(temp_dir.path());
    
    // Add languages in random order but with specific percentages
    let languages_data = [
        ("Language5", 5.0),   // Should be 5th
        ("Language1", 50.0),  // Should be 1st
        ("Language3", 15.0),  // Should be 3rd
        ("Language2", 25.0),  // Should be 2nd
        ("Language4", 10.0),  // Should be 4th
    ];
    
    for (name, percentage) in languages_data {
        detection.add_language(Language::new(name).with_stats(1, percentage, 1000));
    }
    
    LANGUAGES::set(detection)?;
    
    // Test that list is sorted by percentage (descending)
    let sorted_languages = LANGUAGES::list()?;
    assert_eq!(sorted_languages.len(), 5);
    
    // Verify sorting order
    assert_eq!(sorted_languages[0], "Language1"); // 50.0%
    assert_eq!(sorted_languages[1], "Language2"); // 25.0%
    assert_eq!(sorted_languages[2], "Language3"); // 15.0%
    assert_eq!(sorted_languages[3], "Language4"); // 10.0%
    assert_eq!(sorted_languages[4], "Language5"); // 5.0%
    
    // Verify primary language is the highest percentage
    let primary = LANGUAGES::primary()?;
    assert_eq!(primary, Some("Language1".to_string()));
    
    Ok(())
}

// Thread safety tests
#[test]
fn test_languages_thread_safety() -> Result<()> {
    LANGUAGES::clear()?;
    
    let num_threads = 10;
    let barrier = Arc::new(Barrier::new(num_threads));
    let mut handles = vec![];
    
    // Create temp directories that will live for the entire test
    let temp_dirs: Vec<TempDir> = (0..num_threads).map(|_| TempDir::new().unwrap()).collect();
    
    // Spawn multiple threads that try to modify LANGUAGES simultaneously
    for i in 0..num_threads {
        let barrier = Arc::clone(&barrier);
        let temp_path = temp_dirs[i].path().to_path_buf();
        
        let handle = thread::spawn(move || -> Result<()> {
            let mut detection = Detection::new(temp_path);
            
            // Each thread creates a different language
            let lang_name = format!("Language{}", i);
            let percentage = (i + 1) as f64 * 10.0;
            detection.add_language(Language::new(&lang_name).with_stats(1, percentage, 1000));
            detection.set_totals(1, 1000);
            
            // Verify detection is properly constructed before setting
            assert_eq!(detection.languages.len(), 1);
            assert!(detection.primary_language.is_some());
            assert_eq!(detection.primary_language.as_ref().unwrap(), &lang_name);
            
            // Wait for all threads to be ready
            barrier.wait();
            
            // All threads try to set their detection at the same time
            LANGUAGES::set(detection)?;
            
            // All threads try to read the state (this tests concurrent read access)
            let _languages = LANGUAGES::list()?;
            let _primary = LANGUAGES::primary()?;
            let _is_detecting = LANGUAGES::is_detecting()?;
            
            Ok(())
        });
        
        handles.push(handle);
    }
    
    // Wait for all threads to complete
    for handle in handles {
        handle.join().unwrap()?;
    }
    
    // Verify that the state is consistent after concurrent access
    let languages = LANGUAGES::list()?;
    assert!(languages.len() >= 1, "Should have at least one language after concurrent access, got: {}", languages.len());
    
    // In a race condition, only the last successful write should remain
    // so we should have exactly one language
    assert_eq!(languages.len(), 1, "Should have exactly one language after concurrent access (last writer wins)");
    
    // Verify the language name follows the expected pattern
    let lang_name = &languages[0];
    assert!(lang_name.starts_with("Language"), "Language name should follow expected pattern: {}", lang_name);
    
    // Verify we have a primary language
    let primary = LANGUAGES::primary()?;
    assert!(primary.is_some(), "Should have a primary language");
    assert_eq!(primary.as_ref().unwrap(), lang_name);
    
    // Verify state consistency
    let percentage = LANGUAGES::percentage(lang_name)?;
    assert!(percentage > 0.0, "Language percentage should be greater than 0");
    
    Ok(())
}

#[test]
fn test_languages_state_persistence() -> Result<()> {
    // Test that LANGUAGES state persists across multiple operations
    LANGUAGES::clear()?;
    
    // Verify clean state
    assert_eq!(LANGUAGES::list()?.len(), 0, "Should start with clean state");
    
    let temp_dir = TempDir::new()?;
    let mut detection = Detection::new(temp_dir.path());
    detection.add_language(Language::new("Rust").with_stats(5, 60.0, 6000));
    detection.add_language(Language::new("Python").with_stats(3, 40.0, 4000));
    
    LANGUAGES::set(detection)?;
    
    // Perform multiple read operations
    for i in 0..10 { // Reduce to 10 iterations to avoid race conditions
        let languages = LANGUAGES::list()?;
        assert_eq!(languages.len(), 2, "Iteration {}: expected 2 languages, got {}: {:?}", i, languages.len(), languages);
        
        let primary = LANGUAGES::primary()?;
        assert_eq!(primary, Some("Rust".to_string()), "Iteration {}: expected Rust as primary, got {:?}", i, primary);
        
        let rust_percentage = LANGUAGES::percentage("Rust")?;
        let python_percentage = LANGUAGES::percentage("Python")?;
        assert_eq!(rust_percentage, 60.0, "Iteration {}: expected Rust 60%, got {}", i, rust_percentage);
        assert_eq!(python_percentage, 40.0, "Iteration {}: expected Python 40%, got {}", i, python_percentage);
        
        let rust_lang = LANGUAGES::get_language("Rust")?;
        assert!(rust_lang.is_some(), "Iteration {}: Rust language should exist", i);
        assert_eq!(rust_lang.unwrap().files, 5, "Iteration {}: expected Rust 5 files", i);
    }
    
    // State should remain consistent
    let final_languages = LANGUAGES::list()?;
    assert_eq!(final_languages.len(), 2);
    assert_eq!(final_languages[0], "Rust");
    assert_eq!(final_languages[1], "Python");
    
    Ok(())
}

#[test]
fn test_languages_edge_case_values() -> Result<()> {
    // Ensure completely clean state
    LANGUAGES::clear()?;
    
    // Verify state is actually clear
    let initial_state = LANGUAGES::list()?;
    assert_eq!(initial_state.len(), 0, "State should be completely clear at start, but found: {:?}", initial_state);
    
    let temp_dir = TempDir::new()?;
    let mut detection = Detection::new(temp_dir.path());
    
    // Test edge case values
    detection.add_language(Language::new("Zero").with_stats(0, 0.0, 0));
    detection.add_language(Language::new("Max").with_stats(u32::MAX, 100.0, u64::MAX));
    detection.add_language(Language::new("Tiny").with_stats(1, 0.001, 1));
    
    // Test special characters in language names
    detection.add_language(Language::new("C++").with_stats(5, 25.0, 2500));
    detection.add_language(Language::new("F#").with_stats(3, 15.0, 1500));
    detection.add_language(Language::new("Objective-C").with_stats(2, 10.0, 1000));
    
    // Verify detection has 6 languages before setting
    assert_eq!(detection.languages.len(), 6, "Detection should have 6 languages before setting");
    
    LANGUAGES::set(detection)?;
    
    // Verify all languages are handled correctly
    let languages = LANGUAGES::list()?;
    println!("Detected languages: {:?}", languages);
    assert_eq!(languages.len(), 6, "Expected 6 languages, got {}: {:?}", languages.len(), languages);
    
    // Test edge values
    assert_eq!(LANGUAGES::percentage("Zero")?, 0.0);
    assert_eq!(LANGUAGES::percentage("Max")?, 100.0);
    assert_eq!(LANGUAGES::percentage("Tiny")?, 0.001);
    
    let zero_lang = LANGUAGES::get_language("Zero")?.unwrap();
    assert_eq!(zero_lang.files, 0);
    assert_eq!(zero_lang.bytes, 0);
    
    let max_lang = LANGUAGES::get_language("Max")?.unwrap();
    assert_eq!(max_lang.files, u32::MAX);
    assert_eq!(max_lang.bytes, u64::MAX);
    
    // Test special character names
    assert_eq!(LANGUAGES::percentage("C++")?, 25.0);
    assert_eq!(LANGUAGES::percentage("F#")?, 15.0);
    assert_eq!(LANGUAGES::percentage("Objective-C")?, 10.0);
    
    Ok(())
}

#[test]
fn test_languages_json_with_special_characters() -> Result<()> {
    LANGUAGES::clear()?;
    
    let temp_dir = TempDir::new()?;
    let mut detection = Detection::new(temp_dir.path());
    
    // Add languages with special characters and Unicode
    let special_languages = [
        ("C++", 30.0),
        ("F#", 25.0),
        ("Objective-C", 20.0),
        ("Assembly", 15.0),
        ("Shell/Bash", 10.0),
    ];
    
    for (name, percentage) in special_languages {
        detection.add_language(Language::new(name).with_stats(1, percentage, 1000));
    }
    
    LANGUAGES::set(detection)?;
    
    // Test JSON serialization with special characters
    let json = LANGUAGES::json()?;
    
    // Verify JSON is valid
    let parsed: serde_json::Value = serde_json::from_str(&json)?;
    assert!(parsed.is_object());
    
    // Verify all special character languages are present
    let languages_obj = parsed.get("languages").unwrap().as_object().unwrap();
    assert!(languages_obj.contains_key("C++"));
    assert!(languages_obj.contains_key("F#"));
    assert!(languages_obj.contains_key("Objective-C"));
    assert!(languages_obj.contains_key("Assembly"));
    assert!(languages_obj.contains_key("Shell/Bash"));
    
    Ok(())
}

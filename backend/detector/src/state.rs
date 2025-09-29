//! Global state management for language detection

use crate::types::{Detection, Language, Result};
use once_cell::sync::Lazy;
use serde_json;
use std::collections::HashMap;
use std::sync::RwLock;

/// Global LANGUAGES variable - contains the current detection state
static LANGUAGES_STATE: Lazy<RwLock<LanguageState>> = Lazy::new(|| {
    RwLock::new(LanguageState::default())
});

#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct LanguageState {
    pub current_detection: Option<Detection>,
    pub languages: HashMap<String, Language>,
    pub primary_language: Option<String>,
    pub is_detecting: bool,
    pub last_updated: u64,
}

impl Default for LanguageState {
    fn default() -> Self {
        Self {
            current_detection: None,
            languages: HashMap::new(),
            primary_language: None,
            is_detecting: false,
            last_updated: 0,
        }
    }
}

impl LanguageState {
    pub fn update_from_detection(&mut self, detection: Detection) {
        self.current_detection = Some(detection.clone());
        self.languages = detection.languages;
        self.primary_language = detection.primary_language;
        self.is_detecting = false;
        self.last_updated = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap_or_default()
            .as_secs();
    }
    
    pub fn set_detecting(&mut self, detecting: bool) {
        self.is_detecting = detecting;
    }
    
    pub fn clear(&mut self) {
        *self = Self::default();
    }
    
    pub fn to_json(&self) -> Result<String> {
        Ok(serde_json::to_string(self)?)
    }
    
    pub fn get_languages_list(&self) -> Vec<String> {
        let mut langs: Vec<(String, f64)> = self.languages
            .iter()
            .map(|(name, lang)| (name.clone(), lang.percentage))
            .collect();
        
        langs.sort_by(|a, b| b.1.partial_cmp(&a.1).unwrap_or(std::cmp::Ordering::Equal));
        langs.into_iter().map(|(name, _)| name).collect()
    }
}

/// Public interface to the global LANGUAGES state
pub struct LANGUAGES;

impl LANGUAGES {
    /// Get current detection state
    pub fn get() -> Result<LanguageState> {
        LANGUAGES_STATE
            .read()
            .map(|state| state.clone())
            .map_err(|_| crate::types::Error::LockError)
    }
    
    /// Update the global state with a new detection
    pub fn set(detection: Detection) -> Result<()> {
        LANGUAGES_STATE
            .write()
            .map_err(|_| crate::types::Error::LockError)?
            .update_from_detection(detection);
        Ok(())
    }
    
    /// Set the detecting status
    pub fn set_detecting(detecting: bool) -> Result<()> {
        LANGUAGES_STATE
            .write()
            .map_err(|_| crate::types::Error::LockError)?
            .set_detecting(detecting);
        Ok(())
    }
    
    /// Clear the current state
    pub fn clear() -> Result<()> {
        LANGUAGES_STATE
            .write()
            .map_err(|_| crate::types::Error::LockError)?
            .clear();
        Ok(())
    }
    
    /// Get the primary language
    pub fn primary() -> Result<Option<String>> {
        Ok(LANGUAGES_STATE
            .read()
            .map_err(|_| crate::types::Error::LockError)?
            .primary_language
            .clone())
    }
    
    /// Get all languages as a sorted list
    pub fn list() -> Result<Vec<String>> {
        Ok(LANGUAGES_STATE
            .read()
            .map_err(|_| crate::types::Error::LockError)?
            .get_languages_list())
    }
    
    /// Get languages as JSON string for Perl integration
    pub fn json() -> Result<String> {
        LANGUAGES_STATE
            .read()
            .map_err(|_| crate::types::Error::LockError)?
            .to_json()
    }
    
    /// Check if detection is currently running
    pub fn is_detecting() -> Result<bool> {
        Ok(LANGUAGES_STATE
            .read()
            .map_err(|_| crate::types::Error::LockError)?
            .is_detecting)
    }
    
    /// Get language by name
    pub fn get_language(name: &str) -> Result<Option<Language>> {
        Ok(LANGUAGES_STATE
            .read()
            .map_err(|_| crate::types::Error::LockError)?
            .languages
            .get(name)
            .cloned())
    }
    
    /// Get language percentage
    pub fn percentage(name: &str) -> Result<f64> {
        Ok(LANGUAGES_STATE
            .read()
            .map_err(|_| crate::types::Error::LockError)?
            .languages
            .get(name)
            .map(|lang| lang.percentage)
            .unwrap_or(0.0))
    }
}

//! Language Detection Module for Scantron
//! 
//! High-performance language detection using SherlockIO with FFI bindings for Perl integration.

pub mod cache;
pub mod config;
pub mod detector;
pub mod ffi;
pub mod state;
pub mod types;

pub use detector::Detector;
pub use state::LANGUAGES;
pub use types::{Detection, Language, Result};

use once_cell::sync::Lazy;
use std::sync::RwLock;
use tracing_subscriber;

/// Global detector instance
static DETECTOR: Lazy<RwLock<Detector>> = Lazy::new(|| {
    RwLock::new(Detector::new())
});

/// Initialize the language detection system
pub fn init() -> Result<()> {
    // Initialize logging
    tracing_subscriber::fmt::init();
    
    // Initialize detector
    let mut detector = DETECTOR.write()
        .map_err(|_| types::Error::LockError)?;
    
    detector.init()?;
    
    Ok(())
}

/// Get the global detector instance
pub fn detector() -> std::result::Result<std::sync::RwLockReadGuard<'static, Detector>, types::Error> {
    DETECTOR.read().map_err(|_| types::Error::LockError)
}

/// Get the mutable global detector instance
pub fn detector_mut() -> std::result::Result<std::sync::RwLockWriteGuard<'static, Detector>, types::Error> {
    DETECTOR.write().map_err(|_| types::Error::LockError)
}

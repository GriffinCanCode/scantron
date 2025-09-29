//! Caching layer for language detection results

use crate::types::{Detection, Result};
use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::RwLock;
use std::time::{Duration, SystemTime};
use tracing::{debug, warn};

#[derive(Debug, Clone)]
struct CacheEntry {
    detection: Detection,
    created_at: SystemTime,
    ttl: Duration,
}

impl CacheEntry {
    fn new(detection: Detection, ttl: Duration) -> Self {
        Self {
            detection,
            created_at: SystemTime::now(),
            ttl,
        }
    }
    
    fn is_expired(&self) -> bool {
        SystemTime::now()
            .duration_since(self.created_at)
            .unwrap_or(Duration::ZERO) > self.ttl
    }
}

pub struct Cache {
    entries: RwLock<HashMap<PathBuf, CacheEntry>>,
    default_ttl: Duration,
    max_entries: usize,
}

impl Cache {
    pub fn new() -> Self {
        Self {
            entries: RwLock::new(HashMap::new()),
            default_ttl: Duration::from_secs(3600), // 1 hour
            max_entries: 1000,
        }
    }
    
    pub fn with_ttl(mut self, ttl: Duration) -> Self {
        self.default_ttl = ttl;
        self
    }
    
    pub fn with_max_entries(mut self, max_entries: usize) -> Self {
        self.max_entries = max_entries;
        self
    }
    
    pub fn get(&self, path: &Path) -> Result<Option<Detection>> {
        let entries = self.entries.read()
            .map_err(|_| crate::types::Error::LockError)?;
        
        if let Some(entry) = entries.get(path) {
            if entry.is_expired() {
                debug!("Cache entry expired for path: {:?}", path);
                return Ok(None);
            }
            
            debug!("Cache hit for path: {:?}", path);
            return Ok(Some(entry.detection.clone()));
        }
        
        debug!("Cache miss for path: {:?}", path);
        Ok(None)
    }
    
    pub fn set(&self, path: &Path, detection: &Detection) -> Result<()> {
        let mut entries = self.entries.write()
            .map_err(|_| crate::types::Error::LockError)?;
        
        // Check if we need to evict entries
        if entries.len() >= self.max_entries {
            self.evict_oldest(&mut entries);
        }
        
        let entry = CacheEntry::new(detection.clone(), self.default_ttl);
        entries.insert(path.to_path_buf(), entry);
        
        debug!("Cached detection for path: {:?}", path);
        Ok(())
    }
    
    pub fn remove(&self, path: &Path) -> Result<bool> {
        let mut entries = self.entries.write()
            .map_err(|_| crate::types::Error::LockError)?;
        
        Ok(entries.remove(path).is_some())
    }
    
    pub fn clear(&self) -> Result<()> {
        let mut entries = self.entries.write()
            .map_err(|_| crate::types::Error::LockError)?;
        
        entries.clear();
        debug!("Cache cleared");
        Ok(())
    }
    
    pub fn cleanup_expired(&self) -> Result<usize> {
        let mut entries = self.entries.write()
            .map_err(|_| crate::types::Error::LockError)?;
        
        let initial_count = entries.len();
        entries.retain(|path, entry| {
            let expired = entry.is_expired();
            if expired {
                debug!("Removing expired cache entry: {:?}", path);
            }
            !expired
        });
        
        let removed = initial_count - entries.len();
        if removed > 0 {
            debug!("Cleaned up {} expired cache entries", removed);
        }
        
        Ok(removed)
    }
    
    pub fn size(&self) -> Result<usize> {
        let entries = self.entries.read()
            .map_err(|_| crate::types::Error::LockError)?;
        Ok(entries.len())
    }
    
    pub fn stats(&self) -> Result<CacheStats> {
        let entries = self.entries.read()
            .map_err(|_| crate::types::Error::LockError)?;
        
        let total_entries = entries.len();
        let expired_entries = entries.values()
            .filter(|entry| entry.is_expired())
            .count();
        
        Ok(CacheStats {
            total_entries,
            active_entries: total_entries - expired_entries,
            expired_entries,
            max_entries: self.max_entries,
            default_ttl_seconds: self.default_ttl.as_secs(),
        })
    }
    
    fn evict_oldest(&self, entries: &mut HashMap<PathBuf, CacheEntry>) {
        // Simple LRU eviction - remove oldest entry by creation time
        if let Some((oldest_path, _)) = entries
            .iter()
            .min_by_key(|(_, entry)| entry.created_at)
            .map(|(path, entry)| (path.clone(), entry.clone()))
        {
            entries.remove(&oldest_path);
            warn!("Evicted oldest cache entry: {:?}", oldest_path);
        }
    }
}

impl Default for Cache {
    fn default() -> Self {
        Self::new()
    }
}

#[derive(Debug, Clone)]
pub struct CacheStats {
    pub total_entries: usize,
    pub active_entries: usize,
    pub expired_entries: usize,
    pub max_entries: usize,
    pub default_ttl_seconds: u64,
}

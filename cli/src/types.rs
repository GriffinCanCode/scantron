use serde::{Deserialize, Serialize};
use std::collections::HashMap;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Profile {
    pub id: String,
    pub name: String,
    pub description: Option<String>,
    pub patterns: Vec<Pattern>,
    pub extractors: Option<Vec<Extractor>>,
    pub file_filter: FileFilter,
    pub created_at: u64,
    pub updated_at: Option<u64>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Pattern {
    pub name: String,
    pub regex: String,
    pub description: Option<String>,
    pub flags: Option<Vec<String>>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Extractor {
    pub r#type: String,
    pub path: String,
    pub description: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct FileFilter {
    pub extensions: Option<Vec<String>>,
    pub include_patterns: Option<Vec<String>>,
    pub exclude_patterns: Option<Vec<String>>,
    pub max_size: Option<u64>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Scan {
    pub id: String,
    pub profile_id: String,
    pub target: Target,
    pub status: ScanStatus,
    pub parallel_jobs: u32,
    pub max_depth: u32,
    pub follow_symlinks: bool,
    pub created_at: u64,
    pub started_at: Option<u64>,
    pub completed_at: Option<u64>,
    pub stopped_at: Option<u64>,
    pub failed_at: Option<u64>,
    pub error: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Target {
    pub path: String,
    pub r#type: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum ScanStatus {
    Pending,
    Running,
    Completed,
    Stopped,
    Failed,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ScanResult {
    pub matches: Vec<Match>,
    pub stats: ScanStats,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Match {
    pub file: String,
    pub line: u32,
    pub column: u32,
    pub pattern_name: String,
    pub content: String,
    pub context: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ScanStats {
    pub files_scanned: u32,
    pub matches_found: u32,
    pub duration_ms: u64,
    pub errors: u32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CreateScanRequest {
    pub profile_id: String,
    pub target: Target,
    pub parallel_jobs: Option<u32>,
    pub max_depth: Option<u32>,
    pub follow_symlinks: Option<bool>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CreateProfileRequest {
    pub name: String,
    pub description: Option<String>,
    pub patterns: Vec<Pattern>,
    pub extractors: Option<Vec<Extractor>>,
    pub file_filter: FileFilter,
}

// API Response wrappers
#[derive(Debug, Deserialize)]
pub struct ApiResponse<T> {
    #[serde(flatten)]
    pub data: T,
}

#[derive(Debug, Deserialize)]
pub struct ScanResponse {
    pub scan: Scan,
}

#[derive(Debug, Deserialize)]
pub struct ScansResponse {
    pub scans: Vec<Scan>,
}

#[derive(Debug, Deserialize)]
pub struct ProfileResponse {
    pub profile: Profile,
}

#[derive(Debug, Deserialize)]
pub struct ProfilesResponse {
    pub profiles: Vec<Profile>,
}

#[derive(Debug, Deserialize)]
pub struct ResultResponse {
    pub result: ScanResult,
}

#[derive(Debug, Deserialize)]
pub struct ErrorResponse {
    pub error: String,
    pub details: Option<HashMap<String, Vec<String>>>,
}

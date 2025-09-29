pub mod scan;
pub mod profiles;
pub mod results;
pub mod server;
pub mod status;

use clap::{Parser, Subcommand, ValueEnum};
use std::path::PathBuf;

#[derive(Parser)]
#[command(name = "scantron")]
#[command(about = "Universal code & configuration scanner with advanced pattern matching")]
#[command(version)]
#[command(author = "Scantron Team")]
#[command(long_about = "Scantron is a fast, modern CLI for universal code and configuration scanning.\n\nFeatures:\n• Multi-language pattern detection\n• Real-time progress tracking\n• Multiple output formats\n• Profile-based scanning\n• WebSocket live updates")]
#[command(help_template = "{before-help}{name} {version}\n{author-with-newline}{about-with-newline}\n{usage-heading} {usage}\n\n{all-args}{after-help}")]
pub struct Cli {
    /// Backend server URL
    #[arg(long, env = "SCANTRON_URL", default_value = "http://localhost:3000", help = "Backend server URL")]
    pub server_url: String,
    
    /// Output format (table, json, csv, plain)
    #[arg(long, global = true, value_enum, default_value = "table", help = "Output format for results")]
    pub format: OutputFormat,
    
    /// Enable verbose output with detailed information
    #[arg(short, long, global = true, help = "Enable verbose logging and detailed output")]
    pub verbose: bool,
    
    /// Enable quiet mode (minimal output)
    #[arg(short, long, global = true, conflicts_with = "verbose", help = "Suppress non-essential output")]
    pub quiet: bool,
    
    /// Configuration file path
    #[arg(short, long, global = true, env = "SCANTRON_CONFIG", help = "Path to configuration file")]
    pub config: Option<PathBuf>,
    
    #[command(subcommand)]
    pub command: Commands,
}

#[derive(ValueEnum, Clone, Debug)]
pub enum OutputFormat {
    /// Formatted table output (default)
    Table,
    /// JSON format for programmatic use
    Json,
    /// Comma-separated values format
    Csv,
    /// Plain text format
    Plain,
}

#[derive(Subcommand)]
pub enum Commands {
    /// Run a security or code scan
    Scan(ScanArgs),
    /// Manage scan profiles
    Profiles(ProfileArgs),
    /// View scan results
    Results(ResultsArgs),
    /// Start/stop the backend server
    Server(ServerArgs),
    /// Check server status
    Status,
}

#[derive(Parser, Clone)]
#[command(about = "Run a security or code scan (direct mode by default, --server for persistence)")]
pub struct ScanArgs {
    /// Target directory or file to scan
    #[arg(value_name = "PATH", help = "Target directory or file to scan")]
    pub target: PathBuf,
    
    /// Profile ID or name to use for scanning
    #[arg(short, long, value_name = "PROFILE", help = "Profile ID or name to use for scanning")]
    pub profile: Option<String>,
    
    /// Regex patterns to search for
    #[arg(short = 'e', long, value_name = "PATTERN", help = "Regex patterns to search for (can be used multiple times)")]
    pub pattern: Vec<String>,
    
    /// File extensions to include (e.g., js,py,rs)
    #[arg(long, value_delimiter = ',', value_name = "EXTS", help = "Comma-separated list of file extensions to include")]
    pub ext: Vec<String>,
    
    /// Patterns to exclude from scanning
    #[arg(long, value_delimiter = ',', value_name = "PATTERNS", help = "Comma-separated list of exclude patterns")]
    pub exclude: Vec<String>,
    
    /// Number of parallel worker threads
    #[arg(short, long, default_value = "4", value_name = "N", help = "Number of parallel worker threads to use")]
    pub jobs: u32,
    
    /// Maximum file size to scan (in bytes)
    #[arg(long, value_name = "BYTES", help = "Skip files larger than this size (in bytes)")]
    pub max_size: Option<u64>,
    
    /// Follow symbolic links during scanning
    #[arg(long, help = "Follow symbolic links (default: false)")]
    pub follow_links: bool,
    
    /// Output file path for results
    #[arg(short, long, value_name = "FILE", help = "Write results to a file instead of stdout")]
    pub output: Option<PathBuf>,
    
    /// Exit with error code if matches are found
    #[arg(long, help = "Exit with error code 1 if any matches are found")]
    pub fail_on_match: bool,
    
    /// Enable quiet mode (minimal output)
    #[arg(short, long, help = "Suppress non-essential output")]
    pub quiet: bool,
    
    /// Enable watch mode for continuous scanning
    #[arg(short, long, help = "Enable continuous scanning with live updates")]
    pub watch: bool,
    
    /// Maximum directory depth to scan
    #[arg(long, value_name = "DEPTH", help = "Maximum directory depth to scan (default: unlimited)")]
    pub max_depth: Option<u32>,
    
    /// Scan timeout in seconds
    #[arg(long, value_name = "SECONDS", help = "Timeout for the scan operation in seconds")]
    pub timeout: Option<u64>,
    
    /// Use server for scanning (enables persistence, web UI, progress tracking)
    #[arg(long, help = "Use backend server for scanning (enables persistence, web UI, and progress tracking)")]
    pub server: bool,
}

#[derive(Parser, Clone)]
pub struct ProfileArgs {
    #[command(subcommand)]
    pub action: ProfileAction,
}

#[derive(Subcommand, Clone)]
pub enum ProfileAction {
    /// List all profiles
    List,
    /// Show profile details
    Show {
        /// Profile ID or name
        id: String,
    },
    /// Create a new profile
    Create {
        /// Profile name
        name: String,
        /// Profile description
        #[arg(short, long)]
        description: Option<String>,
        /// JSON file with profile definition
        #[arg(short, long)]
        file: Option<PathBuf>,
    },
    /// Update existing profile
    Update {
        /// Profile ID
        id: String,
        /// JSON file with updated profile definition
        #[arg(short, long)]
        file: PathBuf,
    },
    /// Delete a profile
    Delete {
        /// Profile ID
        id: String,
    },
}

#[derive(Parser, Clone)]
pub struct ResultsArgs {
    /// Scan ID to show results for
    scan_id: Option<String>,
    
    /// List recent scan results
    #[arg(short, long)]
    pub list: bool,
    
    /// Export format
    #[arg(short, long, value_enum)]
    pub export: Option<ExportFormat>,
    
    /// Filter by pattern name
    #[arg(long)]
    pub pattern: Option<String>,
    
    /// Filter by file path
    #[arg(long)]
    pub file: Option<String>,
}

#[derive(ValueEnum, Clone, Debug)]
pub enum ExportFormat {
    Json,
    Csv,
    Html,
}

#[derive(Parser, Clone)]
pub struct ServerArgs {
    #[command(subcommand)]
    pub action: ServerAction,
}

#[derive(Subcommand, Clone)]
pub enum ServerAction {
    /// Start the backend server
    Start {
        /// Port to run on
        #[arg(short, long, default_value = "3000")]
        port: u16,
        /// Host to bind to
        #[arg(long, default_value = "localhost")]
        host: String,
        /// Run in background
        #[arg(short, long)]
        daemon: bool,
    },
    /// Stop the backend server
    Stop,
    /// Restart the backend server
    Restart,
    /// Show server logs
    Logs {
        /// Follow log output
        #[arg(short, long)]
        follow: bool,
    },
}

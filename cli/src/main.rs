mod cli;
mod client;
mod output;
mod server;
mod tui;
mod types;

use anyhow::Result;
use clap::Parser;
use cli::{Cli, Commands};
use tracing::{error, info, warn};
use tracing_subscriber::{EnvFilter, fmt::format::FmtSpan};

// Configuration loading function
async fn load_user_configuration(cli: &mut cli::Cli) -> anyhow::Result<()> {
    // This is a stub - implement actual config loading logic here
    // For now, just validate that we can access the config path
    if let Some(config_path) = &cli.config {
        if !config_path.exists() {
            return Err(anyhow::anyhow!("Configuration file not found: {}", config_path.display()));
        }
    }
    Ok(())
}

// Initialize logging and tracing
fn init_logging(verbose: bool, quiet: bool) {
    let filter = if verbose {
        EnvFilter::new("debug")
    } else if quiet {
        EnvFilter::new("error")
    } else {
        EnvFilter::new("info")
    };
    
    tracing_subscriber::fmt()
        .with_env_filter(filter)
        .with_span_events(FmtSpan::CLOSE)
        .with_target(false)
        .init();
}

#[tokio::main]
async fn main() -> Result<()> {
    let mut cli = Cli::parse();
    
    // Initialize logging based on CLI flags
    init_logging(cli.verbose, cli.quiet);
    
    // Log startup information
    info!("Starting Scantron CLI v{}", env!("CARGO_PKG_VERSION"));
    info!("Server URL: {}", cli.server_url);
    info!("Output format: {:?}", cli.format);
    
    // Handle configuration loading if specified
    if let Some(config_path) = &cli.config {
        info!("Loading configuration from: {}", config_path.display());
        // Load configuration from default locations
        // Priority: CLI args > env vars > config file > defaults
        if let Err(e) = load_user_configuration(&mut cli).await {
            warn!("Failed to load configuration: {}", e);
        }
    }
    
    // Execute the command with enhanced error handling
    let result = match &cli.command {
        Commands::Scan(args) => {
            info!("Starting scan operation");
            cli::scan::run(args.clone(), &cli).await
        }
        Commands::Profiles(args) => {
            info!("Managing profiles");
            cli::profiles::run(args.clone(), &cli).await
        }
        Commands::Results(args) => {
            info!("Fetching results");
            cli::results::run(args.clone(), &cli).await
        }
        Commands::Server(args) => {
            info!("Managing server");
            cli::server::run(args.clone(), &cli).await
        }
        Commands::Status => {
            info!("Checking status");
            cli::status::run(&cli).await
        }
    };
    
    // Handle the result with proper error reporting
    match result {
        Ok(()) => {
            info!("Command completed successfully");
            Ok(())
        }
        Err(e) => {
            error!("Command failed: {}", e);
            if cli.verbose {
                error!("Full error chain: {:?}", e);
            }
            std::process::exit(1);
        }
    }
}

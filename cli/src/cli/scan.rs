use anyhow::{Context, Result};
use colored::*;
use indicatif::{ProgressBar, ProgressStyle};
use std::time::Duration;
use tokio::time::sleep;
use tracing::debug;

use crate::cli::{Cli, OutputFormat, ScanArgs};
use crate::client::ScantronClient;
use crate::output::OutputFormatter;
use crate::server;
use crate::tui::TerminalUI;
use crate::types::*;

pub async fn run(args: ScanArgs, cli: &Cli) -> Result<()> {
    // Server mode - use backend server for persistence and web UI
    if args.server {
        return run_server_scan(args, cli).await;
    }

    // Default: Direct scanning mode - fast, no server needed
    run_direct_scan(args, cli).await
}

async fn run_server_scan(args: ScanArgs, cli: &Cli) -> Result<()> {
    let client = ScantronClient::new(cli.server_url.clone());
    let tui = TerminalUI::new();
    
    if !args.quiet {
        println!("{} Using server mode (persistence enabled)", "🌐".blue());
    }
    
    // Check if server is running, start if needed
    if !client.health_check().await? {
        if !args.quiet {
            println!("{} Starting backend server...", "⚡".yellow());
        }
        server::start_if_needed().await?;
        client.wait_for_server(30).await?;
    }
    
    // Determine the profile to use
    let profile = match resolve_profile(&client, &args).await? {
        Some(p) => p,
        None => return Ok(()), // Error already printed
    };
    
    if !args.quiet {
        println!(
            "{} Scanning {} with profile '{}'",
            "🔍".blue(),
            args.target.display(),
            profile.name.cyan()
        );
    }
    
    // Create and start scan
    let scan_request = CreateScanRequest {
        profile_id: profile.id.clone(),
        target: Target {
            path: args.target.to_string_lossy().to_string(),
            r#type: None,
        },
        parallel_jobs: Some(args.jobs),
        max_depth: None,
        follow_symlinks: Some(args.follow_links),
    };
    
    let scan = client.create_scan(scan_request).await?;
    let scan = client.start_scan(&scan.id).await?;
    
    if !args.quiet {
        println!(
            "{} Scan started (ID: {})",
            "▶".green(),
            scan.id[..8].bright_black()
        );
    }
    
    // Show progress with enhanced UI if not in quiet mode
    let final_scan = if args.quiet || cli.quiet {
        wait_for_completion_quiet(&client, &scan.id).await?
    } else if args.watch {
        tui.show_scan_progress(&client, &scan.id, &profile.name).await?
    } else {
        tui.show_scan_progress(&client, &scan.id, &profile.name).await?
    };
    
    // Get and display results
    let results = client.get_scan_results(&final_scan.id).await?;
    
    let format = if args.output.is_some() {
        OutputFormat::Json // Always use JSON for file output
    } else {
        cli.format.clone() // Use CLI-specified format
    };
    
    let mut formatter = if let Some(output_path) = &args.output {
        let file = std::fs::File::create(output_path)
            .with_context(|| format!("Failed to create output file: {}", output_path.display()))?;
        OutputFormatter::with_writer(format, Box::new(file))
    } else {
        OutputFormatter::new(format)
    };
    
    if !args.quiet {
        match final_scan.status {
            ScanStatus::Completed => {
                println!(
                    "{} Scan completed in {}ms",
                    "✓".green().bold(),
                    results.stats.duration_ms.to_string().cyan()
                );
            }
            ScanStatus::Failed => {
                eprintln!(
                    "{} Scan failed: {}",
                    "✗".red().bold(),
                    final_scan.error.as_deref().unwrap_or("Unknown error")
                );
                std::process::exit(1);
            }
            _ => {
                eprintln!("{} Scan ended with unexpected status: {:?}", "⚠".yellow(), final_scan.status);
            }
        }
        println!(); // Empty line before results
    }
    
    formatter.print_scan_results(&results)?;
    
    // Handle fail-on-match option
    if args.fail_on_match && results.stats.matches_found > 0 {
        if !args.quiet {
            eprintln!(
                "\n{} Found {} matches, exiting with error code",
                "⚠".yellow().bold(),
                results.stats.matches_found.to_string().red()
            );
        }
        std::process::exit(1);
    }
    
    Ok(())
}

async fn resolve_profile(client: &ScantronClient, args: &ScanArgs) -> Result<Option<Profile>> {
    if let Some(profile_ref) = &args.profile {
        // Try to find profile by ID or name
        let profiles = client.list_profiles().await?;
        
        // Try exact ID match first
        if let Some(profile) = profiles.iter().find(|p| p.id == *profile_ref) {
            return Ok(Some(profile.clone()));
        }
        
        // Try name match
        if let Some(profile) = profiles.iter().find(|p| p.name == *profile_ref) {
            return Ok(Some(profile.clone()));
        }
        
        eprintln!("{} Profile '{}' not found", "Error:".red().bold(), profile_ref);
        return Ok(None);
    }
    
    // No profile specified, create a quick profile from CLI args
    if !args.pattern.is_empty() || !args.ext.is_empty() {
        let patterns: Vec<Pattern> = args.pattern.iter().enumerate().map(|(i, pattern)| {
            Pattern {
                name: format!("cli-pattern-{}", i + 1),
                regex: pattern.clone(),
                description: Some("CLI pattern".to_string()),
                flags: None,
            }
        }).collect();
        
        if patterns.is_empty() {
            eprintln!("{} No profile specified and no patterns provided", "Error:".red().bold());
            eprintln!("Use --profile <name> or --pattern <regex>");
            return Ok(None);
        }
        
        let profile_req = CreateProfileRequest {
            name: "cli-temp-profile".to_string(),
            description: Some("Temporary profile from CLI arguments".to_string()),
            patterns,
            extractors: None,
            file_filter: FileFilter {
                extensions: if args.ext.is_empty() { None } else { Some(args.ext.clone()) },
                include_patterns: None,
                exclude_patterns: if args.exclude.is_empty() { None } else { Some(args.exclude.clone()) },
                max_size: args.max_size,
            },
        };
        
        let profile = client.create_profile(profile_req).await?;
        return Ok(Some(profile));
    }
    
    // No profile and no patterns - show available profiles
    let profiles = client.list_profiles().await?;
    
    if profiles.is_empty() {
        eprintln!("{} No profiles available. Create one first or use --pattern", "Error:".red().bold());
    } else {
        eprintln!("{} No profile specified. Available profiles:", "Error:".red().bold());
        for profile in &profiles {
            eprintln!("  {} - {}", profile.name.cyan(), profile.description.as_deref().unwrap_or(""));
        }
        eprintln!("\nUse: scantron scan --profile <name> {}", args.target.display());
    }
    
    Ok(None)
}

async fn wait_for_completion_quiet(client: &ScantronClient, scan_id: &str) -> Result<Scan> {
    loop {
        let scan = client.get_scan(scan_id).await?;
        
        match scan.status {
            ScanStatus::Completed | ScanStatus::Failed | ScanStatus::Stopped => {
                return Ok(scan);
            }
            _ => {
                sleep(Duration::from_secs(1)).await;
            }
        }
    }
}

async fn show_progress_bar(client: &ScantronClient, scan_id: &str) -> Result<Scan> {
    let pb = ProgressBar::new_spinner();
    pb.set_style(
        ProgressStyle::default_spinner()
            .template("{spinner:.blue} {msg}")
            .expect("Invalid progress bar template")
    );
    pb.set_message("Scanning files...");
    pb.enable_steady_tick(Duration::from_millis(100));
    
    let result = loop {
        let scan = client.get_scan(scan_id).await?;
        
        match scan.status {
            ScanStatus::Completed => {
                pb.set_style(
                    ProgressStyle::default_spinner()
                        .template("{prefix:.bold.dim} {msg}")
                        .expect("Invalid progress bar template")
                );
                pb.set_prefix("✓");
                pb.set_message("Scan completed");
                pb.finish();
                break scan;
            }
            ScanStatus::Failed => {
                pb.set_style(
                    ProgressStyle::default_spinner()
                        .template("{prefix:.bold.dim} {msg}")
                        .expect("Invalid progress bar template")
                );
                pb.set_prefix("✗");
                pb.set_message("Scan failed");
                pb.finish();
                break scan;
            }
            ScanStatus::Stopped => {
                pb.set_style(
                    ProgressStyle::default_spinner()
                        .template("{prefix:.bold.dim} {msg}")
                        .expect("Invalid progress bar template")
                );
                pb.set_prefix("⏸");
                pb.set_message("Scan stopped");
                pb.finish();
                break scan;
            }
            _ => {
                sleep(Duration::from_millis(500)).await;
            }
        }
    };
    
    Ok(result)
}

/// Direct scan without server - uses Perl backend directly (default mode)
async fn run_direct_scan(args: ScanArgs, cli: &Cli) -> Result<()> {
    use std::process::Command;
    
    if !args.quiet {
        println!("{} Running direct scan (fast, no server needed)", "⚡".blue());
    }

    // Find backend directory
    let backend_dir = find_backend_directory()?;
    
    // Load profile from JSON file or create temporary one
    let profile_data = if let Some(profile_name) = &args.profile {
        load_profile_from_file(profile_name)?
    } else if !args.pattern.is_empty() {
        create_temp_profile(&args)?
    } else {
        return Err(anyhow::anyhow!("No profile specified and no patterns provided. Use --profile or --pattern"));
    };

    if !args.quiet {
        println!("{} Using profile: {}", "📋".cyan(), profile_data["name"].as_str().unwrap_or("unknown"));
    }

    // Create temp profile file
    let profile_json = serde_json::to_string_pretty(&profile_data)?;
    let temp_profile = std::env::temp_dir().join(format!("scantron-profile-{}.json", std::process::id()));
    std::fs::write(&temp_profile, profile_json)?;

    // Run Perl scanner directly
    let start_time = std::time::Instant::now();
    let output = Command::new("perl")
        .current_dir(&backend_dir)
        .env("RUST_LOG", "error") // Suppress Rust detector log output
        .arg("-I")
        .arg("lib")
        .arg("-e")
        .arg(&format!(r#"
use strict;
use warnings;
use JSON::MaybeXS qw(decode_json encode_json);
use Scantron::Scanner::Engine;
use Path::Tiny;

# Load profile
my $profile_data = decode_json(path('{}')->slurp_utf8);

# Create scanner
my $engine = Scantron::Scanner::Engine->new(
    profile => $profile_data,
    target => {{ path => '{}' }},
    max_workers => {}
);

# Run scan
my $result = $engine->scan;
$result->{{stats}}->{{duration_ms}} = int({} * 1000);

print encode_json($result);
"#, 
            temp_profile.display(),
            args.target.display(),
            args.jobs,
            start_time.elapsed().as_millis()
        ))
        .output()
        .context("Failed to run Perl scanner")?;

    // Clean up temp file
    let _ = std::fs::remove_file(&temp_profile);

    if !output.status.success() {
        let stderr = String::from_utf8_lossy(&output.stderr);
        return Err(anyhow::anyhow!("Scan failed: {}", stderr));
    }

    // Parse results
    let results_json = String::from_utf8_lossy(&output.stdout);
    let scan_result: serde_json::Value = serde_json::from_str(&results_json)
        .context("Failed to parse scan results")?;

    // Convert to our result format
    let results = convert_perl_results(scan_result)?;
    
    let duration = start_time.elapsed();
    
    if !args.quiet {
        println!(
            "{} Direct scan completed in {}ms", 
            "✓".green().bold(),
            duration.as_millis().to_string().cyan()
        );
        println!();
    }

    // Output results
    let format = if args.output.is_some() {
        OutputFormat::Json
    } else {
        cli.format.clone()
    };

    let mut formatter = if let Some(output_path) = &args.output {
        let file = std::fs::File::create(output_path)
            .with_context(|| format!("Failed to create output file: {}", output_path.display()))?;
        OutputFormatter::with_writer(format, Box::new(file))
    } else {
        OutputFormatter::new(format)
    };

    formatter.print_scan_results(&results)?;

    // Handle fail-on-match
    if args.fail_on_match && results.stats.matches_found > 0 {
        if !args.quiet {
            eprintln!(
                "\n{} Found {} matches, exiting with error code",
                "⚠".yellow().bold(),
                results.stats.matches_found.to_string().red()
            );
        }
        std::process::exit(1);
    }

    Ok(())
}

fn find_backend_directory() -> Result<std::path::PathBuf> {
    let current_dir = std::env::current_dir()?;
    
    let candidates = [
        current_dir.join("backend"),
        current_dir.join("../backend"),
        current_dir.parent().map(|p| p.join("backend")).unwrap_or_else(|| current_dir.join("backend")),
    ];
    
    for candidate in &candidates {
        if candidate.join("lib/Scantron/Scanner/Engine.pm").exists() {
            return Ok(candidate.clone());
        }
    }
    
    anyhow::bail!("Could not find backend directory with Perl modules")
}

fn load_profile_from_file(profile_name: &str) -> Result<serde_json::Value> {
    use std::path::Path;
    
    // Try profile-templates directory first
    let profile_templates = Path::new("profile-templates");
    let profile_file = if profile_name.ends_with(".json") {
        profile_templates.join(profile_name)
    } else {
        profile_templates.join(format!("{}.json", profile_name))
    };
    
    if profile_file.exists() {
        let content = std::fs::read_to_string(&profile_file)
            .with_context(|| format!("Failed to read profile file: {}", profile_file.display()))?;
        return Ok(serde_json::from_str(&content)?);
    }
    
    // Try profiles directory
    let profiles = Path::new("profiles");
    let profile_file = if profile_name.ends_with(".json") {
        profiles.join(profile_name)
    } else {
        profiles.join(format!("{}.json", profile_name))
    };
    
    if profile_file.exists() {
        let content = std::fs::read_to_string(&profile_file)
            .with_context(|| format!("Failed to read profile file: {}", profile_file.display()))?;
        return Ok(serde_json::from_str(&content)?);
    }
    
    anyhow::bail!("Profile '{}' not found in profile-templates/ or profiles/", profile_name)
}

fn create_temp_profile(args: &ScanArgs) -> Result<serde_json::Value> {
    use serde_json::json;
    
    let patterns: Vec<serde_json::Value> = args.pattern.iter().enumerate().map(|(i, pattern)| {
        json!({
            "name": format!("cli-pattern-{}", i + 1),
            "regex": pattern,
            "description": "CLI pattern"
        })
    }).collect();
    
    Ok(json!({
        "name": "cli-temp-profile",
        "description": "Temporary profile from CLI arguments",
        "patterns": patterns,
        "file_filter": {
            "extensions": if args.ext.is_empty() { serde_json::Value::Null } else { serde_json::to_value(&args.ext)? },
            "exclude_patterns": if args.exclude.is_empty() { serde_json::Value::Null } else { serde_json::to_value(&args.exclude)? },
            "max_size": args.max_size.map(serde_json::to_value).transpose()?.unwrap_or(serde_json::Value::Null)
        }
    }))
}

fn convert_perl_results(perl_result: serde_json::Value) -> Result<ScanResult> {
    Ok(ScanResult {
        matches: perl_result["matches"].as_array().unwrap_or(&Vec::new()).iter().map(|m| {
            Match {
                file: m["file"].as_str().unwrap_or("").to_string(),
                line: m["line"].as_u64().unwrap_or(0) as u32,
                column: m["column"].as_u64().unwrap_or(0) as u32,
                pattern_name: m["pattern_name"].as_str().unwrap_or("").to_string(),
                content: m["content"].as_str().unwrap_or("").to_string(),
                context: m["context"].as_array().unwrap_or(&Vec::new()).iter()
                    .map(|c| c.as_str().unwrap_or("").to_string())
                    .collect(),
            }
        }).collect(),
        stats: ScanStats {
            files_scanned: perl_result["stats"]["files_scanned"].as_u64().unwrap_or(0) as u32,
            matches_found: perl_result["stats"]["matches_found"].as_u64().unwrap_or(0) as u32,
            duration_ms: perl_result["stats"]["duration_ms"].as_u64().unwrap_or(0),
            errors: 0,
        },
    })
}

async fn watch_scan_progress(client: &ScantronClient, scan_id: &str, cli: &Cli) -> Result<Scan> {
    // WebSocket connection for real-time updates
    if let Ok(ws_url) = format!("{}/api/v1/ws", cli.server_url.trim_end_matches('/'))
        .replace("http://", "ws://")
        .replace("https://", "wss://")
        .parse::<url::Url>() {
        debug!("WebSocket URL available: {}", ws_url);
        // WebSocket implementation would go here for real-time scan updates
    }
    // For now, fall back to progress bar
    show_progress_bar(client, scan_id).await
}

use anyhow::{Context, Result};
use colored::*;

use crate::cli::{Cli, OutputFormat, ResultsArgs};
use crate::client::ScantronClient;
use crate::output::OutputFormatter;
use crate::server;
use crate::tui::TerminalUI;

pub async fn run(args: ResultsArgs, cli: &Cli) -> Result<()> {
    let client = ScantronClient::new(cli.server_url.clone());
    let _tui = TerminalUI::new();
    
    // Check if server is running, start if needed
    if !client.health_check().await? {
        println!("{} Starting backend server...", "⚡".yellow());
        server::start_if_needed().await?;
        client.wait_for_server(30).await?;
    }
    
    if args.list {
        // List recent scans with results
        let scans = client.list_scans().await?;
        let completed_scans: Vec<_> = scans.into_iter()
            .filter(|s| matches!(s.status, crate::types::ScanStatus::Completed))
            .take(10) // Show last 10 completed scans
            .collect();
            
        if completed_scans.is_empty() {
            println!("{} No completed scans found", "ℹ".blue());
            return Ok(());
        }
        
        let mut formatter = OutputFormatter::new(cli.format.clone());
        formatter.print_scans(&completed_scans)?;
        
    } else if let Some(ref scan_id) = args.scan_id {
        // Show results for specific scan
        let scan = client.get_scan(&scan_id).await
            .with_context(|| format!("Failed to get scan '{}'", scan_id))?;
            
        if !matches!(scan.status, crate::types::ScanStatus::Completed) {
            println!(
                "{} Scan '{}' is not completed (status: {:?})",
                "⚠".yellow(),
                scan_id[..8].bright_black(),
                scan.status
            );
            
            if matches!(scan.status, crate::types::ScanStatus::Failed) {
                if let Some(error) = &scan.error {
                    println!("Error: {}", error.red());
                }
            }
            return Ok(());
        }
        
        let results = client.get_scan_results(&scan_id).await
            .with_context(|| format!("Failed to get results for scan '{}'", scan_id))?;
            
        // Apply filters if specified
        let filtered_results = apply_filters(&results, &args);
        
        let format = if let Some(export_format) = args.export {
            match export_format {
                crate::cli::ExportFormat::Json => OutputFormat::Json,
                crate::cli::ExportFormat::Csv => OutputFormat::Csv,
                crate::cli::ExportFormat::Html => {
                    // HTML export implementation - create styled HTML table
                    println!("<html><head><title>Scantron Results</title></head>");
                    println!("<body><h1>Scan Results</h1>");
                    OutputFormat::Table // Use table format as base for now
                }
            }
        } else {
            cli.format.clone()
        };
        
        let mut formatter = OutputFormatter::new(format);
        formatter.print_scan_results(&filtered_results)?;
        
    } else {
        // Default: show last scan results
        let scans = client.list_scans().await?;
        
        let last_completed = scans.into_iter()
            .filter(|s| matches!(s.status, crate::types::ScanStatus::Completed))
            .max_by_key(|s| s.completed_at.unwrap_or(0));
            
        match last_completed {
            Some(scan) => {
                println!(
                    "{} Showing results for scan '{}' ({})",
                    "📊".blue(),
                    scan.id[..8].bright_black(),
                    crate::output::format_timestamp(scan.created_at).green()
                );
                
                let results = client.get_scan_results(&scan.id).await?;
                let filtered_results = apply_filters(&results, &args);
                
                let mut formatter = OutputFormatter::new(cli.format.clone());
                formatter.print_scan_results(&filtered_results)?;
            }
            None => {
                println!("{} No completed scans found", "ℹ".blue());
                println!("Run a scan first: {}", "scantron scan --profile <profile> <path>".cyan());
            }
        }
    }
    
    Ok(())
}

fn apply_filters(results: &crate::types::ScanResult, args: &ResultsArgs) -> crate::types::ScanResult {
    let mut filtered_matches = results.matches.clone();
    
    // Filter by pattern name if specified
    if let Some(pattern_filter) = &args.pattern {
        filtered_matches.retain(|m| m.pattern_name.contains(pattern_filter));
    }
    
    // Filter by file path if specified
    if let Some(file_filter) = &args.file {
        filtered_matches.retain(|m| m.file.contains(file_filter));
    }
    
    crate::types::ScanResult {
        matches: filtered_matches.clone(),
        stats: crate::types::ScanStats {
            matches_found: filtered_matches.len() as u32,
            ..results.stats.clone()
        }
    }
}

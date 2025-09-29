use anyhow::Result;
use console::{style, Term};
use indicatif::{ProgressBar, ProgressStyle, MultiProgress};
use std::time::Duration;
use tokio::time::sleep;

use crate::types::*;
use crate::client::ScantronClient;

/// Modern terminal user interface for enhanced user experience
pub struct TerminalUI {
    term: Term,
    multi_progress: MultiProgress,
}

impl TerminalUI {
    pub fn new() -> Self {
        Self {
            term: Term::stdout(),
            multi_progress: MultiProgress::new(),
        }
    }
    
    /// Display a stylized banner
    pub fn show_banner(&self) -> Result<()> {
        let banner = r#"
╔═══════════════════════════════════════════════════════════════╗
║  ███████╗ ██████╗ █████╗ ███╗   ██╗████████╗██████╗  ██████╗  ║
║  ██╔════╝██╔════╝██╔══██╗████╗  ██║╚══██╔══╝██╔══██╗██╔═══██╗ ║
║  ███████╗██║     ███████║██╔██╗ ██║   ██║   ██████╔╝██║   ██║ ║
║  ╚════██║██║     ██╔══██║██║╚██╗██║   ██║   ██╔══██╗██║   ██║ ║
║  ███████║╚██████╗██║  ██║██║ ╚████║   ██║   ██║  ██║╚██████╔╝ ║
║  ╚══════╝ ╚═════╝╚═╝  ╚═╝╚═╝  ╚═══╝   ╚═╝   ╚═╝  ╚═╝ ╚═════╝  ║
╚═══════════════════════════════════════════════════════════════╝"#;
        
        println!("{}", style(banner).cyan());
        println!("{}", style("Universal Code & Configuration Scanner").dim());
        println!();
        Ok(())
    }
    
    /// Create and manage an enhanced progress bar for scanning
    pub async fn show_scan_progress(&self, client: &ScantronClient, scan_id: &str, profile_name: &str) -> Result<Scan> {
        // Create main progress bar for scan status
        let pb_main = self.multi_progress.add(ProgressBar::new_spinner());
        pb_main.set_style(
            ProgressStyle::default_spinner()
                .template("{spinner:.blue} {msg}")
                .unwrap()
                .tick_chars("⠁⠂⠄⡀⢀⠠⠐⠈ ")
        );
        
        // Create secondary progress bar for file count
        let pb_files = self.multi_progress.add(ProgressBar::new(100));
        pb_files.set_style(
            ProgressStyle::default_bar()
                .template("{msg} [{elapsed_precise}] [{bar:30.cyan/blue}] {pos}/{len} files ({percent}%)")
                .unwrap()
                .progress_chars("━━╾─")
        );
        
        pb_main.set_message(format!("🔍 Scanning with profile '{}'", profile_name));
        pb_files.set_message("Files processed");
        
        let result = loop {
            let scan = client.get_scan(scan_id).await?;
            
            match scan.status {
                ScanStatus::Running => {
                    // Update progress based on scan stats (if available)
                    pb_main.inc(1);
                    pb_files.inc(1);
                    sleep(Duration::from_millis(500)).await;
                }
                ScanStatus::Completed => {
                    pb_main.set_style(
                        ProgressStyle::default_spinner()
                            .template("{prefix:.bold.green} {msg}")
                            .unwrap()
                    );
                    pb_main.set_prefix("✓");
                    pb_main.set_message(format!("Scan completed successfully"));
                    pb_main.finish();
                    
                    pb_files.set_style(
                        ProgressStyle::default_bar()
                            .template("{msg} [{elapsed_precise}] {prefix:.green} Complete")
                            .unwrap()
                    );
                    pb_files.set_prefix("✓");
                    pb_files.finish();
                    
                    break scan;
                }
                ScanStatus::Failed => {
                    pb_main.set_style(
                        ProgressStyle::default_spinner()
                            .template("{prefix:.bold.red} {msg}")
                            .unwrap()
                    );
                    pb_main.set_prefix("✗");
                    pb_main.set_message(format!("Scan failed: {}", scan.error.as_deref().unwrap_or("Unknown error")));
                    pb_main.finish();
                    
                    pb_files.set_style(
                        ProgressStyle::default_bar()
                            .template("{msg} {prefix:.red} Failed")
                            .unwrap()
                    );
                    pb_files.set_prefix("✗");
                    pb_files.finish();
                    
                    break scan;
                }
                ScanStatus::Stopped => {
                    pb_main.set_style(
                        ProgressStyle::default_spinner()
                            .template("{prefix:.bold.yellow} {msg}")
                            .unwrap()
                    );
                    pb_main.set_prefix("⏸");
                    pb_main.set_message("Scan stopped");
                    pb_main.finish();
                    
                    pb_files.finish_and_clear();
                    break scan;
                }
                _ => {
                    pb_main.set_message("Preparing scan...");
                    sleep(Duration::from_millis(250)).await;
                }
            }
        };
        
        Ok(result)
    }
    
    /// Display scan results with enhanced formatting
    pub fn display_results_summary(&self, results: &ScanResult) -> Result<()> {
        println!();
        
        // Summary header
        println!("{}", style("════ SCAN RESULTS ════").cyan().bold());
        
        // Statistics with icons and colors
        println!("📁 Files scanned: {}", style(results.stats.files_scanned).blue().bold());
        println!("🎯 Matches found: {}", style(results.stats.matches_found).yellow().bold());
        println!("⏱️  Duration: {}ms", style(results.stats.duration_ms).green().bold());
        
        if results.stats.errors > 0 {
            println!("⚠️  Errors: {}", style(results.stats.errors).red().bold());
        }
        
        if results.matches.is_empty() {
            println!("\n{}", style("🎉 No security issues found!").green().bold());
        } else {
            println!("\n{}", style("⚠️  Security issues detected:").yellow().bold());
            println!("{}", style("─".repeat(50)).dim());
        }
        
        Ok(())
    }
    
    /// Display an enhanced error message
    pub fn show_error(&self, title: &str, message: &str) -> Result<()> {
        println!("{} {}", style("✗").red().bold(), style(title).red().bold());
        println!("  {}", style(message).dim());
        Ok(())
    }
    
    /// Display a success message
    pub fn show_success(&self, message: &str) -> Result<()> {
        println!("{} {}", style("✓").green().bold(), style(message).green());
        Ok(())
    }
    
    /// Display an informational message
    pub fn show_info(&self, message: &str) -> Result<()> {
        println!("{} {}", style("ℹ").blue().bold(), message);
        Ok(())
    }
    
    /// Clear the terminal screen
    pub fn clear(&self) -> Result<()> {
        self.term.clear_screen()?;
        Ok(())
    }
    
    /// Check if terminal supports colors and interactive features
    pub fn is_interactive(&self) -> bool {
        self.term.is_term() && atty::is(atty::Stream::Stdout)
    }
}

impl Default for TerminalUI {
    fn default() -> Self {
        Self::new()
    }
}

// Add atty dependency to Cargo.toml for terminal detection

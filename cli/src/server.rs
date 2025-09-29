use anyhow::{Context, Result};
use colored::*;
use std::process::{Command, Stdio};
use std::time::Duration;
use sysinfo::System;
use tokio::time::sleep;

use crate::client::ScantronClient;

pub async fn start_if_needed() -> Result<()> {
    let client = ScantronClient::new("http://localhost:3000".to_string());
    
    if client.health_check().await? {
        return Ok(()); // Server already running
    }
    
    // Check if server process exists but not responding
    if is_server_process_running() {
        println!("{} Server process found but not responding, attempting restart...", "⚠".yellow());
        stop_server().await?;
        sleep(Duration::from_secs(2)).await;
    }
    
    start_server_daemon().await?;
    
    // Wait for server to be ready
    client.wait_for_server(30).await
        .context("Server started but did not become ready in time")?;
    
    Ok(())
}

pub async fn start_server_daemon() -> Result<()> {
    println!("{} Starting Scantron backend server...", "▶".blue());
    
    let backend_dir = find_backend_directory()?;
    
    let mut child = Command::new("./script/scantron")
        .args(&["daemon", "-l", "http://localhost:3000"])
        .current_dir(&backend_dir)
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .stdin(Stdio::null())
        .spawn()
        .context("Failed to start backend server")?;
    
    // Give it a moment to start
    sleep(Duration::from_millis(1000)).await;
    
    // Check if process is still running
    match child.try_wait() {
        Ok(Some(status)) => {
            anyhow::bail!("Backend server exited immediately with status: {}", status);
        }
        Ok(None) => {
            // Still running, good
            println!("{} Backend server started (PID: {})", "✓".green(), child.id());
        }
        Err(e) => {
            anyhow::bail!("Failed to check server process status: {}", e);
        }
    }
    
    Ok(())
}

pub async fn stop_server() -> Result<()> {
    println!("{} Stopping Scantron backend server...", "⏹".yellow());
    
    let mut system = System::new_all();
    system.refresh_all();
    
    let mut found_processes = Vec::new();
    
    // Find processes with "scantron" in the name
    for (pid, process) in system.processes() {
        let name = process.name().to_string_lossy();
        let cmd = process.cmd().iter()
            .map(|s| s.to_string_lossy())
            .collect::<Vec<_>>()
            .join(" ");
        
        if name.contains("scantron") || cmd.contains("script/scantron") {
            found_processes.push(*pid);
        }
    }
    
    if found_processes.is_empty() {
        println!("{} No running Scantron server processes found", "ℹ".blue());
        return Ok(());
    }
    
    for pid in &found_processes {
        println!("{} Terminating process {}", "⏹".yellow(), pid);
        
        // Try graceful shutdown first (SIGTERM)
        #[cfg(unix)]
        {
            let result = Command::new("kill")
                .arg("-TERM")
                .arg(pid.to_string())
                .status();
                
            match result {
                Ok(status) if status.success() => {
                    println!("{} Sent SIGTERM to process {}", "✓".green(), pid);
                }
                _ => {
                    println!("{} Failed to send SIGTERM to process {}", "⚠".yellow(), pid);
                }
            }
        }
        
        #[cfg(windows)]
        {
            let result = Command::new("taskkill")
                .args(&["/PID", &pid.to_string(), "/T"])
                .status();
                
            match result {
                Ok(status) if status.success() => {
                    println!("{} Terminated process {}", "✓".green(), pid);
                }
                _ => {
                    println!("{} Failed to terminate process {}", "⚠".yellow(), pid);
                }
            }
        }
    }
    
    // Wait a bit for graceful shutdown
    sleep(Duration::from_secs(3)).await;
    
    // Check if processes are still running
    let mut system = System::new_all();
    system.refresh_all();
    
    for pid in &found_processes {
        if system.process(*pid).is_some() {
            println!("{} Process {} still running, sending SIGKILL", "⚠".yellow(), pid);
            
            #[cfg(unix)]
            {
                let _ = Command::new("kill")
                    .arg("-KILL")
                    .arg(pid.to_string())
                    .status();
            }
            
            #[cfg(windows)]
            {
                let _ = Command::new("taskkill")
                    .args(&["/PID", &pid.to_string(), "/F", "/T"])
                    .status();
            }
        }
    }
    
    println!("{} Server shutdown complete", "✓".green());
    Ok(())
}

pub async fn restart_server() -> Result<()> {
    println!("{} Restarting Scantron backend server...", "🔄".blue());
    
    stop_server().await?;
    sleep(Duration::from_secs(2)).await;
    start_server_daemon().await?;
    
    let client = ScantronClient::new("http://localhost:3000".to_string());
    client.wait_for_server(30).await?;
    
    println!("{} Server restarted successfully", "✓".green());
    Ok(())
}

pub async fn show_server_status() -> Result<()> {
    let client = ScantronClient::new("http://localhost:3000".to_string());
    
    println!("{} Checking server status...", "🔍".blue());
    
    let is_healthy = client.health_check().await?;
    
    if is_healthy {
        println!("{} Server is running and responding", "✓".green().bold());
        
        // Try to get some basic info
        if let Ok(profiles) = client.list_profiles().await {
            println!("  Profiles available: {}", profiles.len().to_string().cyan());
        }
        
        if let Ok(scans) = client.list_scans().await {
            let running = scans.iter().filter(|s| matches!(s.status, crate::types::ScanStatus::Running)).count();
            println!("  Total scans: {}", scans.len().to_string().cyan());
            if running > 0 {
                println!("  Running scans: {}", running.to_string().yellow());
            }
        }
        
    } else {
        println!("{} Server is not responding", "✗".red().bold());
        
        if is_server_process_running() {
            println!("  {} Process found but not responding", "⚠".yellow());
        } else {
            println!("  {} No server process found", "ℹ".blue());
        }
    }
    
    Ok(())
}

fn is_server_process_running() -> bool {
    let mut system = System::new_all();
    system.refresh_all();
    
    for (_pid, process) in system.processes() {
        let name = process.name().to_string_lossy();
        let cmd = process.cmd().iter()
            .map(|s| s.to_string_lossy())
            .collect::<Vec<_>>()
            .join(" ");
        
        if name.contains("scantron") || cmd.contains("script/scantron") {
            return true;
        }
    }
    
    false
}

fn find_backend_directory() -> Result<std::path::PathBuf> {
    let current_dir = std::env::current_dir()?;
    
    // Try different possible locations
    let candidates = [
        current_dir.join("backend"),
        current_dir.join("../backend"),
        current_dir.parent().map(|p| p.join("backend")).unwrap_or_else(|| current_dir.join("backend")),
    ];
    
    for candidate in &candidates {
        if candidate.join("script/scantron").exists() {
            return Ok(candidate.clone());
        }
    }
    
    // Try to find it by looking for the script
    let output = Command::new("find")
        .args(&[".", "-name", "scantron", "-path", "*/script/scantron"])
        .output()
        .ok();
        
    if let Some(output) = output {
        if output.status.success() {
            let stdout = String::from_utf8_lossy(&output.stdout);
            if let Some(script_path) = stdout.lines().next() {
                if let Some(backend_dir) = std::path::Path::new(script_path).parent().and_then(|p| p.parent()) {
                    return Ok(backend_dir.to_path_buf());
                }
            }
        }
    }
    
    anyhow::bail!(
        "Could not find backend directory. Please run from the project root or set SCANTRON_BACKEND_DIR environment variable"
    )
}

// Additional functions for enhanced server management
pub async fn show_server_logs() -> Result<()> {
    println!("{} Showing server logs...", "📋".blue());
    
    let backend_dir = find_backend_directory()?;
    let log_file = backend_dir.join("logs/scantron.log");
    
    if log_file.exists() {
        let content = std::fs::read_to_string(&log_file)
            .context("Failed to read log file")?;
        
        // Show last 50 lines
        let lines: Vec<&str> = content.lines().collect();
        let start = if lines.len() > 50 { lines.len() - 50 } else { 0 };
        
        for line in &lines[start..] {
            println!("{}", line);
        }
    } else {
        println!("{} No log file found at {}", "ℹ".blue(), log_file.display());
    }
    
    Ok(())
}

pub async fn show_server_logs_follow() -> Result<()> {
    println!("{} Following server logs... (press Ctrl+C to stop)", "📋".blue());
    
    let backend_dir = find_backend_directory()?;
    let log_file = backend_dir.join("logs/scantron.log");
    
    if !log_file.exists() {
        println!("{} No log file found at {}", "ℹ".blue(), log_file.display());
        return Ok(());
    }
    
    // TODO: Implement proper log following with inotify/polling
    // For now, just show the current logs
    show_server_logs().await?;
    
    println!("{} Log following not yet fully implemented. Showing current logs only.", "⚠".yellow());
    
    Ok(())
}

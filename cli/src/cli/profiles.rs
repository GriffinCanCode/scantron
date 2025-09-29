use anyhow::{Context, Result};
use colored::*;
use serde_json;
use std::fs;

use crate::cli::{Cli, ProfileAction, ProfileArgs};
use crate::client::ScantronClient;
use crate::output::OutputFormatter;
use crate::server;
use crate::tui::TerminalUI;
use crate::types::*;

pub async fn run(args: ProfileArgs, cli: &Cli) -> Result<()> {
    let client = ScantronClient::new(cli.server_url.clone());
    let _tui = TerminalUI::new();
    
    // Check if server is running, start if needed
    if !client.health_check().await? {
        println!("{} Starting backend server...", "⚡".yellow());
        server::start_if_needed().await?;
        client.wait_for_server(30).await?;
    }
    
    match args.action {
        ProfileAction::List => {
            let profiles = client.list_profiles().await?;
            let mut formatter = OutputFormatter::new(cli.format.clone());
            formatter.print_profiles(&profiles)?;
        }
        
        ProfileAction::Show { id } => {
            let profile = client.get_profile(&id).await
                .with_context(|| format!("Failed to get profile '{}'", id))?;
            let mut formatter = OutputFormatter::new(cli.format.clone());
            formatter.print_profile(&profile)?;
        }
        
        ProfileAction::Create { name, description, file } => {
            let profile_req = if let Some(file_path) = file {
                // Load profile from JSON file
                let content = fs::read_to_string(&file_path)
                    .with_context(|| format!("Failed to read profile file: {}", file_path.display()))?;
                    
                let mut profile: CreateProfileRequest = serde_json::from_str(&content)
                    .with_context(|| format!("Invalid JSON in profile file: {}", file_path.display()))?;
                    
                // Override name and description if provided
                profile.name = name.clone();
                if let Some(desc) = description {
                    profile.description = Some(desc);
                }
                
                profile
            } else {
                // Create minimal profile with just name/description
                CreateProfileRequest {
                    name: name.clone(),
                    description,
                    patterns: vec![],
                    extractors: None,
                    file_filter: FileFilter {
                        extensions: None,
                        include_patterns: None,
                        exclude_patterns: None,
                        max_size: None,
                    },
                }
            };
            
            let profile = client.create_profile(profile_req).await
                .with_context(|| format!("Failed to create profile '{}'", name))?;
                
            println!(
                "{} Created profile '{}' (ID: {})",
                "✓".green().bold(),
                profile.name.cyan(),
                profile.id[..8].bright_black()
            );
        }
        
        ProfileAction::Update { id, file } => {
            let content = fs::read_to_string(&file)
                .with_context(|| format!("Failed to read profile file: {}", file.display()))?;
                
            let profile_req: CreateProfileRequest = serde_json::from_str(&content)
                .with_context(|| format!("Invalid JSON in profile file: {}", file.display()))?;
                
            let profile = client.update_profile(&id, profile_req).await
                .with_context(|| format!("Failed to update profile '{}'", id))?;
                
            println!(
                "{} Updated profile '{}' (ID: {})",
                "✓".green().bold(),
                profile.name.cyan(),
                profile.id[..8].bright_black()
            );
        }
        
        ProfileAction::Delete { id } => {
            // Get profile info before deletion
            let profile = client.get_profile(&id).await
                .with_context(|| format!("Failed to get profile '{}'", id))?;
                
            client.delete_profile(&id).await
                .with_context(|| format!("Failed to delete profile '{}'", id))?;
                
            println!(
                "{} Deleted profile '{}' (ID: {})",
                "✓".green().bold(),
                profile.name.cyan(),
                profile.id[..8].bright_black()
            );
        }
    }
    
    Ok(())
}

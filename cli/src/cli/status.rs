use anyhow::Result;
use crate::cli::Cli;
use crate::server;
use crate::tui::TerminalUI;

pub async fn run(cli: &Cli) -> Result<()> {
    let tui = TerminalUI::new();
    
    if !cli.quiet {
        tui.show_info(&format!("Checking server status at {}", cli.server_url))?;
    }
    
    server::show_server_status().await
}

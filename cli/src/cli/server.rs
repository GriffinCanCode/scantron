use anyhow::Result;

use crate::cli::{Cli, ServerAction, ServerArgs};
use crate::server;
use crate::tui::TerminalUI;

pub async fn run(args: ServerArgs, cli: &Cli) -> Result<()> {
    let tui = TerminalUI::new();
    match args.action {
        ServerAction::Start { port, host, daemon: _ } => {
            if !cli.quiet {
                tui.show_info(&format!("Starting server on {}:{}", host, port))?;
            }
            server::start_server_daemon().await
        }
        
        ServerAction::Stop => {
            server::stop_server().await
        }
        
        ServerAction::Restart => {
            server::restart_server().await
        }
        
        ServerAction::Logs { follow } => {
            if follow {
                tui.show_info("Following logs... (press Ctrl+C to stop)")?;
                server::show_server_logs_follow().await
            } else {
                server::show_server_logs().await
            }
        }
    }
}

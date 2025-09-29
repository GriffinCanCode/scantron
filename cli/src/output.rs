use anyhow::Result;
use colored::*;
use comfy_table::{Cell, Color, Table};
use serde_json;
use std::io::{self, Write};

use crate::cli::OutputFormat;
use crate::types::*;

pub struct OutputFormatter {
    format: OutputFormat,
    writer: Box<dyn Write>,
}

impl OutputFormatter {
    pub fn new(format: OutputFormat) -> Self {
        Self {
            format,
            writer: Box::new(io::stdout()),
        }
    }
    
    pub fn with_writer(format: OutputFormat, writer: Box<dyn Write>) -> Self {
        Self { format, writer }
    }
    
    pub fn print_profiles(&mut self, profiles: &[Profile]) -> Result<()> {
        match self.format {
            OutputFormat::Table => self.print_profiles_table(profiles),
            OutputFormat::Json => self.print_json(profiles),
            OutputFormat::Csv => self.print_profiles_csv(profiles),
            OutputFormat::Plain => self.print_profiles_plain(profiles),
        }
    }
    
    pub fn print_profile(&mut self, profile: &Profile) -> Result<()> {
        match self.format {
            OutputFormat::Table => self.print_profile_detail(profile),
            OutputFormat::Json => self.print_json(profile),
            OutputFormat::Csv => self.print_profile_csv(profile),
            OutputFormat::Plain => self.print_profile_plain(profile),
        }
    }
    
    pub fn print_scans(&mut self, scans: &[Scan]) -> Result<()> {
        match self.format {
            OutputFormat::Table => self.print_scans_table(scans),
            OutputFormat::Json => self.print_json(scans),
            OutputFormat::Csv => self.print_scans_csv(scans),
            OutputFormat::Plain => self.print_scans_plain(scans),
        }
    }
    
    pub fn print_scan_results(&mut self, results: &ScanResult) -> Result<()> {
        match self.format {
            OutputFormat::Table => self.print_results_table(results),
            OutputFormat::Json => self.print_json(results),
            OutputFormat::Csv => self.print_results_csv(results),
            OutputFormat::Plain => self.print_results_plain(results),
        }
    }
    
    pub fn print_error(&mut self, error: &str) -> Result<()> {
        match self.format {
            OutputFormat::Json => {
                let error_obj = serde_json::json!({ "error": error });
                writeln!(self.writer, "{}", error_obj)?;
            }
            _ => {
                writeln!(self.writer, "{} {}", "Error:".red().bold(), error)?;
            }
        }
        Ok(())
    }
    
    fn print_json<T: serde::Serialize + ?Sized>(&mut self, data: &T) -> Result<()> {
        let json = serde_json::to_string_pretty(data)?;
        writeln!(self.writer, "{}", json)?;
        Ok(())
    }
    
    fn print_profiles_table(&mut self, profiles: &[Profile]) -> Result<()> {
        let mut table = Table::new();
        table.set_header(vec![
            Cell::new("ID").fg(Color::Cyan),
            Cell::new("Name").fg(Color::Cyan),
            Cell::new("Patterns").fg(Color::Cyan),
            Cell::new("Description").fg(Color::Cyan),
        ]);
        
        for profile in profiles {
            table.add_row(vec![
                Cell::new(&profile.id[..8]), // Short ID
                Cell::new(&profile.name),
                Cell::new(profile.patterns.len().to_string()),
                Cell::new(profile.description.as_deref().unwrap_or("-")),
            ]);
        }
        
        writeln!(self.writer, "{}", table)?;
        Ok(())
    }
    
    fn print_profile_detail(&mut self, profile: &Profile) -> Result<()> {
        writeln!(self.writer, "{} {}", "Profile:".cyan().bold(), profile.name.bold())?;
        writeln!(self.writer, "ID: {}", profile.id)?;
        if let Some(desc) = &profile.description {
            writeln!(self.writer, "Description: {}", desc)?;
        }
        writeln!(self.writer, "Patterns: {}", profile.patterns.len())?;
        
        if !profile.patterns.is_empty() {
            writeln!(self.writer, "\n{}", "Patterns:".yellow().bold())?;
            let mut table = Table::new();
            table.set_header(vec![
                Cell::new("Name").fg(Color::Yellow),
                Cell::new("Regex").fg(Color::Yellow),
                Cell::new("Description").fg(Color::Yellow),
            ]);
            
            for pattern in &profile.patterns {
                table.add_row(vec![
                    Cell::new(&pattern.name),
                    Cell::new(&pattern.regex),
                    Cell::new(pattern.description.as_deref().unwrap_or("-")),
                ]);
            }
            writeln!(self.writer, "{}", table)?;
        }
        
        Ok(())
    }
    
    fn print_profiles_csv(&mut self, profiles: &[Profile]) -> Result<()> {
        writeln!(self.writer, "id,name,patterns,description")?;
        for profile in profiles {
            writeln!(
                self.writer,
                "{},{},{},\"{}\"",
                profile.id,
                profile.name,
                profile.patterns.len(),
                profile.description.as_deref().unwrap_or("")
            )?;
        }
        Ok(())
    }
    
    fn print_profiles_plain(&mut self, profiles: &[Profile]) -> Result<()> {
        for profile in profiles {
            writeln!(
                self.writer,
                "{}\t{}\t{}\t{}",
                profile.id,
                profile.name,
                profile.patterns.len(),
                profile.description.as_deref().unwrap_or("-")
            )?;
        }
        Ok(())
    }
    
    fn print_profile_csv(&mut self, profile: &Profile) -> Result<()> {
        writeln!(self.writer, "name,regex,description")?;
        for pattern in &profile.patterns {
            writeln!(
                self.writer,
                "{},\"{}\",\"{}\"",
                pattern.name,
                pattern.regex,
                pattern.description.as_deref().unwrap_or("")
            )?;
        }
        Ok(())
    }
    
    fn print_profile_plain(&mut self, profile: &Profile) -> Result<()> {
        writeln!(self.writer, "Profile: {}", profile.name)?;
        writeln!(self.writer, "ID: {}", profile.id)?;
        if let Some(desc) = &profile.description {
            writeln!(self.writer, "Description: {}", desc)?;
        }
        writeln!(self.writer, "Patterns:")?;
        for pattern in &profile.patterns {
            writeln!(self.writer, "  {} - {}", pattern.name, pattern.regex)?;
        }
        Ok(())
    }
    
    fn print_scans_table(&mut self, scans: &[Scan]) -> Result<()> {
        let mut table = Table::new();
        table.set_header(vec![
            Cell::new("ID").fg(Color::Cyan),
            Cell::new("Status").fg(Color::Cyan),
            Cell::new("Target").fg(Color::Cyan),
            Cell::new("Profile").fg(Color::Cyan),
            Cell::new("Created").fg(Color::Cyan),
        ]);
        
        for scan in scans {
            let status_cell = match scan.status {
                ScanStatus::Completed => Cell::new("completed").fg(Color::Green),
                ScanStatus::Running => Cell::new("running").fg(Color::Yellow),
                ScanStatus::Failed => Cell::new("failed").fg(Color::Red),
                ScanStatus::Stopped => Cell::new("stopped").fg(Color::Magenta),
                ScanStatus::Pending => Cell::new("pending").fg(Color::Blue),
            };
            
            table.add_row(vec![
                Cell::new(&scan.id[..8]),
                status_cell,
                Cell::new(&scan.target.path),
                Cell::new(&scan.profile_id[..8]),
                Cell::new(format_timestamp(scan.created_at)),
            ]);
        }
        
        writeln!(self.writer, "{}", table)?;
        Ok(())
    }
    
    fn print_scans_csv(&mut self, scans: &[Scan]) -> Result<()> {
        writeln!(self.writer, "id,status,target,profile_id,created_at")?;
        for scan in scans {
            writeln!(
                self.writer,
                "{},{},{},{},{}",
                scan.id,
                format!("{:?}", scan.status).to_lowercase(),
                scan.target.path,
                scan.profile_id,
                scan.created_at
            )?;
        }
        Ok(())
    }
    
    fn print_scans_plain(&mut self, scans: &[Scan]) -> Result<()> {
        for scan in scans {
            writeln!(
                self.writer,
                "{}\t{:?}\t{}\t{}",
                scan.id,
                scan.status,
                scan.target.path,
                format_timestamp(scan.created_at)
            )?;
        }
        Ok(())
    }
    
    fn print_results_table(&mut self, results: &ScanResult) -> Result<()> {
        // Print summary first
        writeln!(
            self.writer,
            "\n{} Found {} matches in {} files (scanned in {}ms)\n",
            "Summary:".cyan().bold(),
            results.stats.matches_found.to_string().yellow().bold(),
            results.stats.files_scanned.to_string().blue().bold(),
            results.stats.duration_ms.to_string().green()
        )?;
        
        if results.matches.is_empty() {
            writeln!(self.writer, "{}", "No matches found.".green())?;
            return Ok(());
        }
        
        // Print matches table
        let mut table = Table::new();
        table.set_header(vec![
            Cell::new("File").fg(Color::Cyan),
            Cell::new("Line").fg(Color::Cyan),
            Cell::new("Pattern").fg(Color::Cyan),
            Cell::new("Match").fg(Color::Cyan),
        ]);
        
        for m in &results.matches {
            let file_short = if m.file.len() > 50 {
                format!("...{}", &m.file[m.file.len()-47..])
            } else {
                m.file.clone()
            };
            
            let content_short = if m.content.len() > 80 {
                format!("{}...", &m.content[..77])
            } else {
                m.content.clone()
            };
            
            table.add_row(vec![
                Cell::new(file_short),
                Cell::new(m.line.to_string()).fg(Color::Yellow),
                Cell::new(&m.pattern_name).fg(Color::Magenta),
                Cell::new(content_short),
            ]);
        }
        
        writeln!(self.writer, "{}", table)?;
        Ok(())
    }
    
    fn print_results_csv(&mut self, results: &ScanResult) -> Result<()> {
        writeln!(self.writer, "file,line,column,pattern,content")?;
        for m in &results.matches {
            writeln!(
                self.writer,
                "\"{}\",{},{},\"{}\",\"{}\"",
                m.file,
                m.line,
                m.column,
                m.pattern_name,
                m.content.replace('"', "\"\"") // Escape quotes
            )?;
        }
        Ok(())
    }
    
    fn print_results_plain(&mut self, results: &ScanResult) -> Result<()> {
        writeln!(self.writer, "Files scanned: {}", results.stats.files_scanned)?;
        writeln!(self.writer, "Matches found: {}", results.stats.matches_found)?;
        writeln!(self.writer, "Duration: {}ms", results.stats.duration_ms)?;
        writeln!(self.writer)?;
        
        for m in &results.matches {
            writeln!(self.writer, "{}:{}:{} [{}] {}", 
                m.file, m.line, m.column, m.pattern_name, m.content)?;
        }
        Ok(())
    }
}

pub fn format_timestamp(timestamp: u64) -> String {
    // Convert milliseconds to seconds for chrono
    use std::time::{UNIX_EPOCH, Duration, SystemTime};
    
    let dt = UNIX_EPOCH + Duration::from_millis(timestamp);
    let now = SystemTime::now();
    
    if let Ok(elapsed) = now.duration_since(dt) {
        if elapsed < Duration::from_secs(60) {
            format!("{}s ago", elapsed.as_secs())
        } else if elapsed < Duration::from_secs(3600) {
            format!("{}m ago", elapsed.as_secs() / 60)
        } else if elapsed < Duration::from_secs(86400) {
            format!("{}h ago", elapsed.as_secs() / 3600)
        } else {
            format!("{}d ago", elapsed.as_secs() / 86400)
        }
    } else {
        "unknown".to_string()
    }
}

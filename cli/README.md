# Scantron CLI

Fast, modern command-line interface for the Scantron universal code scanner.

## Features

- **Fast startup** - Rust binary with minimal overhead  
- **Cross-platform** - Single binary for Windows, macOS, Linux
- **Auto-server management** - Starts backend automatically when needed
- **Multiple output formats** - Table, JSON, CSV, plain text
- **Progress indicators** - Live progress bars and status updates
- **Profile management** - Create, list, update scan profiles
- **Rich formatting** - Colored output with clear status indicators

## Installation

### Option 1: Build from source
```bash
cd cli
cargo build --release
./target/release/scantron --help
```

### Option 2: Install to system
```bash
cd cli
cargo install --path .
scantron --help  # Now available globally
```

### Option 3: Use Makefile
```bash
make cli-build      # Build release version
make cli-install    # Install to system
```

## Quick Start

### 1. Security Audit
```bash
# Scan with built-in security profile
scantron scan --profile security-audit ./my-project

# Quick pattern search
scantron scan --pattern "password.*=" --ext js,py,yaml ./src

# Fail CI if secrets found
scantron scan --profile security-audit --fail-on-match --quiet ./
```

### 2. Dependency Analysis
```bash
# Track library versions across projects
scantron scan --profile dependency-audit ./projects

# Find specific dependency
scantron scan --pattern "\"react\":" --ext json ./
```

### 3. Migration Planning 
```bash
# Find all AWS references for Azure migration
scantron scan --profile aws-migration ./infrastructure

# Export results for analysis
scantron scan --profile aws-migration --output results.json ./
```

## Commands

### `scantron scan`
Run a code or configuration scan.

```bash
# Basic scan with profile
scantron scan --profile security-audit ./project

# Custom patterns
scantron scan --pattern "TODO|FIXME" --ext js,py ./src

# Advanced options
scantron scan --profile audit \
  --jobs 8 \
  --exclude "test,spec" \
  --output results.json \
  --fail-on-match \
  ./project
```

**Options:**
- `--profile, -p` - Profile ID or name to use
- `--pattern, -e` - Custom regex patterns (can specify multiple)
- `--ext` - File extensions to include (comma-separated)
- `--exclude` - Exclude patterns (comma-separated) 
- `--jobs, -j` - Number of parallel workers (default: 4)
- `--max-size` - Maximum file size in bytes
- `--follow-links` - Follow symbolic links
- `--output, -o` - Output file for results
- `--fail-on-match` - Exit with error if matches found
- `--quiet, -q` - Minimal output
- `--watch, -w` - Watch mode (continuous scanning)

### `scantron profiles`
Manage scan profiles.

```bash
# List all profiles
scantron profiles list

# Show profile details
scantron profiles show security-audit

# Create from JSON file
scantron profiles create "My Profile" --file profile.json

# Create minimal profile
scantron profiles create "Quick Audit" --description "Basic security scan"

# Update existing profile
scantron profiles update profile-id --file updated-profile.json

# Delete profile
scantron profiles delete profile-id
```

### `scantron results` 
View and export scan results.

```bash
# Show latest scan results
scantron results

# Show specific scan results
scantron results scan-id-12345

# List recent completed scans
scantron results --list

# Filter results
scantron results scan-id --pattern hardcoded --file "src/"

# Export results
scantron results scan-id --export json > report.json
```

### `scantron server`
Manage the backend server.

```bash
# Start server
scantron server start

# Start on custom port
scantron server start --port 8080 --host 0.0.0.0

# Start as daemon
scantron server start --daemon

# Stop server
scantron server stop

# Restart server
scantron server restart

# Show server logs
scantron server logs --follow
```

### `scantron status`
Check server status and health.

```bash
scantron status
```

## Output Formats

### Table (default)
Clean, colored table format for terminal viewing.

### JSON  
Machine-readable format for automation and integration.

```bash
scantron scan --profile audit --format json ./project | jq '.matches[0]'
```

### CSV
Spreadsheet-friendly format for analysis.

```bash
scantron scan --profile audit --format csv ./project > results.csv
```

### Plain Text
Simple text format for Unix pipes and processing.

```bash
scantron scan --profile audit --format plain ./project | grep -i password
```

## Profile Files

Profile files define what patterns to search for and how to process files. See `backend/profile-templates/` directory for examples:

- `security-audit.json` - Comprehensive security scanning
- `aws-migration.json` - AWS service references  
- `dependency-audit.json` - Library version tracking

### Example Profile
```json
{
  "name": "Custom Security Scan",
  "description": "Find API keys and passwords",
  "patterns": [
    {
      "name": "api-keys",
      "regex": "(api[_-]?key)\\s*[=:]\\s*[\"']([^\"']+)",
      "description": "API keys in configuration"
    }
  ],
  "file_filter": {
    "extensions": ["js", "py", "yaml", "json"],
    "exclude_patterns": ["node_modules", "*.min.js"],
    "max_size": 1048576
  }
}
```

## Environment Variables

- `SCANTRON_URL` - Backend server URL (default: http://localhost:3000)
- `SCANTRON_BACKEND_DIR` - Path to backend directory (auto-detected)

## CI/CD Integration

### GitHub Actions
```yaml
- name: Security Scan
  run: |
    ./scantron scan --profile security-audit --fail-on-match --quiet ./
```

### GitLab CI
```yaml
security_scan:
  script:
    - scantron scan --profile security-audit --fail-on-match ./
  artifacts:
    reports:
      junit: scan-results.xml
```

### Jenkins
```groovy
sh 'scantron scan --profile security-audit --output results.json ./'
archiveArtifacts artifacts: 'results.json'
```

## Performance

- **Parallel processing** - Uses all CPU cores effectively
- **Memory efficient** - Streams large files without loading entirely  
- **Fast startup** - Native binary starts in milliseconds
- **Smart caching** - Reuses backend server across multiple runs

## Troubleshooting

### Server won't start
```bash
# Check backend directory
ls backend/script/scantron

# Manual server start
cd backend && ./script/scantron daemon -l http://localhost:3000

# Check logs
scantron server logs
```

### Permission errors
```bash
# Make script executable
chmod +x backend/script/scantron

# Check Perl dependencies
cd backend && cpanm --installdeps .
```

### Build issues
```bash
# Update Rust
rustup update

# Clean build
cargo clean && cargo build --release
```

## Development

```bash
# Debug build
cargo build

# Run tests
cargo test

# Format code
cargo fmt

# Check for issues
cargo clippy
```

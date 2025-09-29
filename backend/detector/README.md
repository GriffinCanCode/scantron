# Scantron Language Detector

A high-performance Rust-based language detection module for the Scantron security scanner, built on top of [SherlockIO](https://github.com/GriffinCanCode/SherlockIO).

## Features

- **Fast & Accurate**: Uses SherlockIO's sophisticated language detection algorithms
- **Smart Filtering**: Automatically excludes dependencies, build artifacts, and cache files
- **Global State Management**: Provides a global `LANGUAGE` variable for integration
- **FFI Integration**: Seamless Perl integration via FFI
- **Extensible**: Clean architecture with strong typing and modular design
- **Testable**: Comprehensive test suite with benchmarks
- **Caching**: Built-in caching layer for performance optimization

## Architecture

```
detector/
├── src/
│   ├── lib.rs          # Main library entry point
│   ├── detector.rs     # Core detection logic
│   ├── types.rs        # Type definitions & error handling
│   ├── ffi.rs          # FFI bindings for Perl
│   ├── cache.rs        # Caching layer
│   ├── config.rs       # Configuration management
│   └── state.rs        # Global state management
├── tests/
│   └── integration.rs  # Integration tests
├── benches/
│   └── detection_bench.rs # Performance benchmarks
└── Cargo.toml
```

## Prerequisites

1. **Rust**: Install from [rustup.rs](https://rustup.rs/)
2. **SherlockIO**: Install with `cargo install sherlock-io`
3. **FFI::Platypus**: Install with `cpanm FFI::Platypus`

## Building

```bash
# Build the detector module
./build_detector.sh

# Build with benchmarks
./build_detector.sh --bench
```

## Usage

### Rust API

```rust
use detector::{Detector, DetectionRequest, LANGUAGES};

// Initialize detector
detector::init()?;

// Create detection request
let request = DetectionRequest::new("/path/to/project");
let detection = detector().detect(request)?;

// Access global state
let primary = LANGUAGES::primary()?;
let languages = LANGUAGES::list()?;
```

### Perl Integration

```perl
use Scantron::Detector;

# Create detector instance
my $detector = Scantron::Detector->new();

# Detect languages
my $result = $detector->detect('/path/to/project');

# Get primary language
my $primary = $detector->get_primary_language();

# Get all languages
my $languages = $detector->get_languages();

# Update global state
$detector->update_global_language_state();
my $global = Scantron::Detector::get_global_language();
```

### Scanner Integration

The detector is automatically integrated into `Scantron::Scanner::Engine`:

```perl
use Scantron::Scanner::Engine;

my $engine = Scantron::Scanner::Engine->new(
    profile => $profile,
    target => { path => '/path/to/scan' },
    max_workers => 4
);

my $results = $engine->scan();

# Results now include language detection
my $languages = $results->{language_detection};
my $primary = $languages->{primary_language};
```

## Configuration

### Rust Configuration

```rust
use detector::types::Config;

let config = Config {
    min_percentage: 5.0,
    max_depth: 200,
    include_hidden: false,
    cache_enabled: true,
    cache_ttl_seconds: 3600,
    excluded_dirs: vec!["node_modules".to_string()],
    excluded_files: vec!["package-lock.json".to_string()],
};
```

### Perl Configuration

```perl
my $result = $detector->detect('/path/to/project',
    min_percentage => 5.0,
    include_hidden => 0,
    max_depth => 200
);
```

## Global State

The detector provides a global `LANGUAGE` variable for integration with existing Scantron code:

### Rust Access

```rust
use detector::LANGUAGES;

// Get current state
let state = LANGUAGES::get()?;
let primary = LANGUAGES::primary()?;
let list = LANGUAGES::list()?;
let percentage = LANGUAGES::percentage("Rust")?;

// Update state
LANGUAGES::set(detection)?;
LANGUAGES::clear()?;
```

### Perl Access

```perl
# Global variable (backward compatibility)
my $global = $Scantron::Detector::LANGUAGE;

# Accessor functions
my $primary = Scantron::Detector::get_global_primary_language();
my $languages = Scantron::Detector::get_global_languages();
```

## API Reference

### Core Types

- **`Language`**: Represents a detected language with statistics
- **`Detection`**: Complete detection result for a directory
- **`DetectionRequest`**: Configuration for a detection operation
- **`Config`**: Detection configuration parameters

### Error Handling

The module uses Rust's `Result` type for error handling:

```rust
pub enum Error {
    Detection(String),
    Io(std::io::Error),
    Serde(serde_json::Error),
    LockError,
    InvalidPath { path: String },
    Config(String),
}
```

### FFI Functions

Available C functions for Perl integration:

- `detector_init()` - Initialize the detector
- `detector_detect(path)` - Detect languages in directory
- `detector_get_primary_language()` - Get primary language
- `detector_get_languages_json()` - Get all languages as JSON
- `detector_clear()` - Clear current state

## Testing

```bash
# Run Rust tests
cd backend/detector
cargo test

# Run Perl tests
cd backend
prove -v t/detector.t

# Run benchmarks
cargo bench
```

## Performance

The detector is optimized for performance:

- **Parallel Processing**: Multi-threaded file processing
- **Smart Caching**: Results cached with TTL
- **Efficient Memory Usage**: Minimal allocations
- **Fast Startup**: Lazy initialization

Typical performance (on 1000 files):
- Detection time: ~100ms
- Memory usage: <10MB
- Cache hit rate: >90%

## Integration Points

### Scanner Engine

Language detection is automatically performed during scans and included in results:

```perl
my $results = $engine->scan();
my $primary_lang = $results->{language_detection}->{primary_language};
```

### WebSocket Updates

Language detection status is broadcast via WebSocket:

```perl
# In Scantron::API::Scan
$self->_notify_language_detected($scan_id, $languages);
```

### API Endpoints

Results include language detection data:

```json
{
  "matches": [...],
  "stats": {
    "files_scanned": 100,
    "matches_found": 5,
    "language_detection": {
      "primary_language": "Rust",
      "languages": {
        "Rust": {"percentage": 65.4, "files": 45},
        "JavaScript": {"percentage": 34.6, "files": 23}
      }
    }
  }
}
```

## Troubleshooting

### Build Issues

1. **Rust not found**: Install Rust from [rustup.rs](https://rustup.rs/)
2. **SherlockIO missing**: Run `cargo install sherlock-io`
3. **FFI::Platypus missing**: Run `cpanm FFI::Platypus`

### Runtime Issues

1. **Library not found**: Run `./build_detector.sh` to build
2. **Detection fails**: Ensure SherlockIO is in PATH
3. **Permission errors**: Check file system permissions

### Debug Mode

Enable debug logging:

```bash
export RUST_LOG=debug
```

## Contributing

1. Follow Rust best practices
2. Maintain strong typing
3. Add tests for new features
4. Update benchmarks for performance changes
5. Document public APIs

## License

Same as Scantron project.

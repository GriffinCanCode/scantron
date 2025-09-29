#!/bin/bash

# Build script for the Scantron language detector module

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DETECTOR_DIR="$SCRIPT_DIR/detector"

echo "Building Scantron Language Detector..."

# Check if Rust is installed
if ! command -v rustc &> /dev/null; then
    echo "Error: Rust is not installed. Please install Rust from https://rustup.rs/"
    exit 1
fi

# Check if cargo is installed
if ! command -v cargo &> /dev/null; then
    echo "Error: Cargo is not installed. Please install Rust with cargo from https://rustup.rs/"
    exit 1
fi

# Check if SherlockIO is installed
if ! command -v sherlock &> /dev/null; then
    echo "Warning: SherlockIO is not installed. Installing now..."
    cargo install sherlock-io
    if ! command -v sherlock &> /dev/null; then
        echo "Error: Failed to install SherlockIO. Please install manually with 'cargo install sherlock-io'"
        exit 1
    fi
fi

# Navigate to detector directory
cd "$DETECTOR_DIR"

# Check if we're in a git repository and if there are changes
if command -v git &> /dev/null && git rev-parse --git-dir > /dev/null 2>&1; then
    if ! git diff --quiet HEAD -- . 2> /dev/null; then
        echo "Warning: There are uncommitted changes in the detector module."
    fi
fi

# Build in release mode for production
echo "Building detector library in release mode..."
cargo build --release

if [ $? -eq 0 ]; then
    echo "✅ Detector library built successfully!"
    
    # Check if the library was created
    if [ -f "target/release/libdetector.so" ] || [ -f "target/release/libdetector.dylib" ] || [ -f "target/release/detector.dll" ]; then
        echo "✅ Library file found in target/release/"
    else
        echo "⚠️ Warning: Library file not found in expected location"
    fi
    
    # Run tests unless --no-test flag is passed
    if [[ ! " $* " =~ " --no-test " ]]; then
        echo "Running detector tests..."
        cargo test --release
        
        if [ $? -eq 0 ]; then
            echo "✅ All tests passed!"
        else
            echo "⚠️ Warning: Some tests failed"
        fi
    else
        echo "Skipping tests (--no-test flag specified)"
    fi
    
    # Run benchmarks if requested
    if [[ " $* " =~ " --bench " ]]; then
        echo "Running performance benchmarks..."
        cargo bench
    fi
    
else
    echo "❌ Failed to build detector library"
    exit 1
fi

# Build debug version for development
echo "Building detector library in debug mode for development..."
cargo build

if [ $? -eq 0 ]; then
    echo "✅ Debug build completed!"
else
    echo "⚠️ Warning: Debug build failed"
fi

echo ""
echo "Build Summary:"
echo "- Release library: target/release/libdetector.*"
echo "- Debug library: target/debug/libdetector.*"
echo "- SherlockIO version: $(sherlock --version 2>/dev/null || echo 'Not found')"
echo ""
echo "Next steps:"
echo "1. Ensure FFI::Platypus is installed in Perl: cpanm FFI::Platypus"
echo "2. Run Perl tests: prove -v backend/t/"
echo "3. Start the Scantron backend server"
echo ""
echo "Language detector is ready for use! 🚀"
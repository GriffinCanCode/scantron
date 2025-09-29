#!/bin/bash

# Build script for the Scantron Zig scanner module - following build_detector.sh patterns

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCANNER_DIR="$SCRIPT_DIR/lib/Scantron/Scanner/zig"

echo "Building Scantron Zig Scanner..."

# Check if Zig is installed
if ! command -v zig &> /dev/null; then
    echo "Error: Zig is not installed. Please install Zig from https://ziglang.org/download/"
    exit 1
fi

echo "Using Zig version: $(zig version)"

# Navigate to scanner directory
cd "$SCANNER_DIR"

# Check if we're in a git repository and if there are changes
if command -v git &> /dev/null && git rev-parse --git-dir > /dev/null 2>&1; then
    if ! git diff --quiet HEAD -- . 2> /dev/null; then
        echo "Warning: There are uncommitted changes in the scanner module."
    fi
fi

# Build in release mode for production
echo "Building scanner library in release mode..."
zig build -Doptimize=ReleaseFast

if [ $? -eq 0 ]; then
    echo "✅ Scanner library built successfully!"
    
    # Check if the library was created
    if [ -f "zig-out/lib/libscantron_scanner.so" ] || [ -f "zig-out/lib/libscantron_scanner.dylib" ] || [ -f "zig-out/lib/libscantron_scanner.dll" ]; then
        echo "✅ Library file found in zig-out/lib/"
    else
        echo "⚠️ Warning: Library file not found in expected location"
    fi
    
    # Run tests unless --no-test flag is passed
    if [[ ! " $* " =~ " --no-test " ]]; then
        echo "Running scanner tests..."
        zig build test
        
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
        zig build bench
    fi
    
else
    echo "❌ Failed to build scanner library"
    exit 1
fi

# Build debug version for development
echo "Building scanner library in debug mode for development..."
zig build -Doptimize=Debug

if [ $? -eq 0 ]; then
    echo "✅ Debug build completed!"
else
    echo "⚠️ Warning: Debug build failed"
fi

echo ""
echo "Build Summary:"
echo "- Release library: zig-out/lib/libscantron_scanner.*"
echo "- Debug library: zig-out/lib/libscantron_scanner.* (debug)"
echo "- Zig version: $(zig version)"
echo ""
echo "Next steps:"
echo "1. Ensure FFI::Platypus is installed in Perl: cpanm FFI::Platypus"
echo "2. Run Perl tests: prove -v backend/t/"
echo "3. Start the Scantron backend server"
echo ""
echo "Zig scanner is ready for use! 🚀"

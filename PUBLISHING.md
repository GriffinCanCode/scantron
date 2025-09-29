# Publishing Scantron

## Current Status ⚠️

**IMPORTANT**: The CLI currently requires the full Scantron installation (Perl backend) to function. Publishing the CLI alone via Cargo won't work for end users.

## Setup Complete ✅

Your `Cargo.toml` and `scantron.rb` are ready for publishing with:
- ✅ Proper metadata for crates.io
- ✅ Homebrew formula template 
- ✅ Clear description about dependencies

## Publishing Options

### Option 1: Publish as-is (Current State)

```bash
# Publish to Cargo (will require users to clone full repo)
cd cli
cargo publish

# For Homebrew, you'll need GitHub releases with binaries
# See GitHub Actions setup below
```

### Option 2: Make CLI Self-Contained (Recommended for Distribution)

To make the CLI truly standalone, you'd need to:
1. Implement direct file scanning in Rust (no Perl dependency)
2. Embed built-in security profiles 
3. Remove backend directory dependency

### Option 3: Docker Distribution

```dockerfile
FROM perl:5.38
# Install all dependencies and bundle everything
```

## GitHub Actions for Releases

Create `.github/workflows/release.yml`:

```yaml
name: Release
on:
  push:
    tags: ['v*']
jobs:
  build:
    strategy:
      matrix:
        include:
          - os: ubuntu-latest
            target: x86_64-unknown-linux-gnu
          - os: macos-latest  
            target: x86_64-apple-darwin
          - os: macos-latest
            target: aarch64-apple-darwin
    runs-on: ${{ matrix.os }}
    steps:
      - uses: actions/checkout@v3
      - uses: actions-rs/toolchain@v1
        with:
          target: ${{ matrix.target }}
      - name: Build
        run: |
          cd cli
          cargo build --release --target ${{ matrix.target }}
      - name: Package
        run: |
          cd cli/target/${{ matrix.target }}/release
          tar czf scantron-v${{ github.ref_name }}-${{ matrix.target }}.tar.gz scantron
      - uses: actions/upload-artifact@v3
        with:
          name: scantron-${{ matrix.target }}
          path: cli/target/${{ matrix.target }}/release/*.tar.gz
```

## Next Steps

1. **Short term**: Publish with clear dependency requirements
2. **Long term**: Consider making CLI self-contained for easier distribution

## Commands

```bash
# Test local build
cd cli && cargo build --release

# Publish to crates.io
cd cli && cargo publish

# Submit to Homebrew (after GitHub releases)
# Fork homebrew-core and add scantron.rb
```

Your package is ready to publish, but users will need the full repo setup!

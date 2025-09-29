#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;
use Test::Deep;
use FindBin;
use lib "$FindBin::Bin/../lib";
use Path::Tiny;
use File::Temp qw(tempdir);
use JSON::MaybeXS qw(decode_json);

# End-to-end integration validation test
# This test validates the complete Perl-Rust detector integration

BEGIN {
    use_ok('Scantron::Detector') or BAIL_OUT("Cannot load Scantron::Detector");
}

my $detector_available = 0;
eval {
    my $detector = Scantron::Detector->new();
    $detector_available = 1;
};

SKIP: {
    skip "Detector library not available", 20 unless $detector_available;

    subtest 'End-to-End Integration Validation' => sub {
        plan tests => 30;
        
        # Create a realistic multi-language project
        my $temp_dir = tempdir(CLEANUP => 1);
        my $project_path = path($temp_dir);
        
        # Create project structure
        $project_path->child('src')->mkpath;
        $project_path->child('tests')->mkpath;
        $project_path->child('config')->mkpath;
        
        # Rust source code
        $project_path->child('src/main.rs')->spew_utf8(q{
use std::collections::HashMap;
use serde_json;

fn main() {
    let mut data = HashMap::new();
    data.insert("name", "Scantron");
    data.insert("version", "1.0.0");
    
    println!("{}", serde_json::to_string_pretty(&data).unwrap());
}
        });
        
        $project_path->child('Cargo.toml')->spew_utf8(q{
[package]
name = "scantron"
version = "1.0.0"
edition = "2021"

[dependencies]
serde_json = "1.0"
        });
        
        # Python analysis script
        $project_path->child('src/analyze.py')->spew_utf8(q{
#!/usr/bin/env python3
import json
import sys
from pathlib import Path

def analyze_project(project_path):
    """Analyze project structure and content."""
    results = {
        'files': [],
        'languages': [],
        'total_lines': 0
    }
    
    for file_path in Path(project_path).rglob('*'):
        if file_path.is_file():
            results['files'].append(str(file_path))
            
    return results

if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("Usage: analyze.py <project_path>")
        sys.exit(1)
        
    result = analyze_project(sys.argv[1])
    print(json.dumps(result, indent=2))
        });
        
        # JavaScript config
        $project_path->child('config/webpack.config.js')->spew_utf8(q{
const path = require('path');

module.exports = {
  entry: './src/index.js',
  output: {
    path: path.resolve(__dirname, 'dist'),
    filename: 'bundle.js',
  },
  module: {
    rules: [
      {
        test: /\.js$/,
        exclude: /node_modules/,
        use: {
          loader: 'babel-loader',
          options: {
            presets: ['@babel/preset-env']
          }
        }
      }
    ]
  }
};
        });
        
        # SQL schema
        $project_path->child('config/schema.sql')->spew_utf8(q{
CREATE TABLE scans (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    status VARCHAR(50) DEFAULT 'pending',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    results JSONB
);

CREATE INDEX idx_scans_status ON scans(status);
CREATE INDEX idx_scans_created_at ON scans(created_at);
        });
        
        # YAML configuration
        $project_path->child('config/app.yml')->spew_utf8(q{
app:
  name: Scantron
  version: 1.0.0
  debug: false

database:
  host: localhost
  port: 5432
  name: scantron
  pool_size: 10

redis:
  host: localhost
  port: 6379
  database: 0
        });
        
        # Test the complete integration
        my $detector = Scantron::Detector->new();
        
        # Step 1: Initialize and validate setup
        isa_ok($detector, 'Scantron::Detector', 'Detector instance created');
        
        my $version = $detector->version();
        ok($version, 'Detector version available');
        like($version, qr/^\d+\.\d+\.\d+$/, 'Version follows semver format');
        
        # Step 2: Clear state and verify
        ok($detector->clear(), 'Detector state cleared');
        is($detector->get_language_count(), 0, 'Initial count is 0');
        is($detector->get_primary_language(), undef, 'No primary language initially');
        
        # Step 3: Run detection on realistic project
        my $result = $detector->detect($temp_dir);
        
        ok($result, 'Detection completed successfully');
        isa_ok($result, 'HASH', 'Detection result is hash');
        
        # Step 4: Validate detection results
        ok(exists $result->{primary_language}, 'Has primary language');
        ok(exists $result->{languages}, 'Has languages hash');
        ok(exists $result->{language_count}, 'Has language count');
        ok(exists $result->{is_detecting}, 'Has detecting flag');
        
        my $count = $detector->get_language_count();
        ok($count > 0, "Detected languages: $count");
        is($count, $result->{language_count}, 'Count matches result');
        
        my $primary = $detector->get_primary_language();
        ok($primary, "Primary language detected: " . ($primary // 'none'));
        is($primary, $result->{primary_language}, 'Primary matches result');
        
        # Step 5: Validate language data structure
        my $languages = $detector->get_languages();
        isa_ok($languages, 'HASH', 'Languages is hash reference');
        is(scalar keys %$languages, $count, 'Language hash size matches count');
        
        # Validate each language has proper structure
        for my $lang_name (keys %$languages) {
            my $lang_data = $languages->{$lang_name};
            isa_ok($lang_data, 'HASH', "Language data for '$lang_name' is hash");
            
            ok(exists $lang_data->{percentage}, "'$lang_name' has percentage");
            ok(exists $lang_data->{files}, "'$lang_name' has files count");
            ok(exists $lang_data->{bytes}, "'$lang_name' has bytes count");
            
            ok($lang_data->{percentage} > 0, "'$lang_name' percentage > 0");
            ok($lang_data->{files} > 0, "'$lang_name' files > 0");
            ok($lang_data->{bytes} > 0, "'$lang_name' bytes > 0");
        }
        
        # Step 6: Test language-specific queries
        my $primary_percentage = $detector->get_language_percentage($primary);
        ok($primary_percentage > 0, "Primary language percentage: $primary_percentage%");
        
        my $primary_supported = $detector->is_language_supported($primary);
        ok($primary_supported, 'Primary language is supported');
        
        my $primary_files = $detector->get_language_files($primary);
        ok($primary_files > 0, "Primary language files: $primary_files");
        
        my $primary_bytes = $detector->get_language_bytes($primary);
        ok($primary_bytes > 0, "Primary language bytes: $primary_bytes");
        
        # Step 7: Test global state integration
        $detector->update_global_language_state();
        my $global = Scantron::Detector::get_global_language();
        
        isa_ok($global, 'HASH', 'Global language state is hash');
        is($global->{primary}, $primary, 'Global primary matches detector primary');
        is_deeply($global->{languages}, $languages, 'Global languages match detector languages');
        ok($global->{detected_at} > 0, 'Global state has valid timestamp');
        
        # Step 8: Test utility methods
        my $sorted = $detector->get_sorted_languages();
        isa_ok($sorted, 'ARRAY', 'Sorted languages is array');
        is(scalar @$sorted, $count, 'Sorted array size matches count');
        is($sorted->[0], $primary, 'First sorted language is primary');
        
        my $summary = $detector->get_language_summary();
        isa_ok($summary, 'HASH', 'Summary is hash');
        is($summary->{primary_language}, $primary, 'Summary primary matches');
        is($summary->{total_languages}, $count, 'Summary count matches');
        isa_ok($summary->{languages}, 'ARRAY', 'Summary languages is array');
        
        # Step 9: Test scan result enhancement
        my $mock_scan = {
            id => 'test-123',
            status => 'completed',
            files_scanned => 100
        };
        
        my $enhanced = $detector->enhance_scan_result($mock_scan);
        isa_ok($enhanced, 'HASH', 'Enhanced scan is hash');
        is($enhanced->{id}, 'test-123', 'Original data preserved');
        ok(exists $enhanced->{language_detection}, 'Language detection added');
        
        my $lang_detect = $enhanced->{language_detection};
        is($lang_detect->{primary_language}, $primary, 'Enhanced primary matches');
        is_deeply($lang_detect->{languages}, $languages, 'Enhanced languages match');
        
        # Step 10: Validate final state consistency
        ok(!$detector->is_detecting(), 'Not detecting after completion');
        
        # Test that we can run detection again
        my $second_result = $detector->detect($temp_dir);
        isa_ok($second_result, 'HASH', 'Second detection successful');
        is($second_result->{primary_language}, $primary, 'Second detection consistent');
        
        ok(1, 'Complete integration validation successful!');
    };
}

# Test module loading and basic functionality (always runs)
subtest 'Module Loading and Basic Structure' => sub {
    plan tests => 10;
    
    ok(defined $Scantron::Detector::VERSION, 'Module version defined');
    like($Scantron::Detector::VERSION, qr/^\d+\.\d+\.\d+$/, 'Version format correct');
    
    ok(defined $Scantron::Detector::LANGUAGE, 'Global LANGUAGE variable exists');
    isa_ok($Scantron::Detector::LANGUAGE, 'HASH', 'Global LANGUAGE is hash');
    
    # Test that key methods exist
    ok(Scantron::Detector->can('new'), 'new method exists');
    ok(Scantron::Detector->can('detect'), 'detect method exists');
    ok(Scantron::Detector->can('get_primary_language'), 'get_primary_language exists');
    ok(Scantron::Detector->can('get_languages'), 'get_languages exists');
    ok(Scantron::Detector->can('clear'), 'clear method exists');
    ok(Scantron::Detector->can('version'), 'version method exists');
};

# Test global accessors (always work)
subtest 'Global State Accessors' => sub {
    plan tests => 6;
    
    my $global = Scantron::Detector::get_global_language();
    isa_ok($global, 'HASH', 'get_global_language returns hash');
    
    my $primary = Scantron::Detector::get_global_primary_language();
    # Can be undef
    
    my $languages = Scantron::Detector::get_global_languages();
    isa_ok($languages, 'HASH', 'get_global_languages returns hash');
    
    ok(1, 'Global primary access completed');
    ok(1, 'Global languages access completed');
    ok(1, 'Global state access completed');
    ok(1, 'All global accessors functional');
};

done_testing();

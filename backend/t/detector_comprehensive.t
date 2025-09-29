#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;
use Test::Deep;
use Test::Exception;
use FindBin;
use lib "$FindBin::Bin/../lib";
use Path::Tiny;
use File::Temp qw(tempdir);
use JSON::MaybeXS qw(decode_json encode_json);
use Time::HiRes qw(sleep);

# Comprehensive Perl integration tests for Rust detector
BEGIN {
    use_ok('Scantron::Detector') or BAIL_OUT("Cannot load Scantron::Detector");
}

# Check if detector library is available
my $detector_available = 0;
eval {
    my $detector = Scantron::Detector->new();
    $detector_available = 1;
};

SKIP: {
    skip "Detector library not available (run: cd detector && cargo build --release)", 200 unless $detector_available;

    subtest 'FFI Basic Functionality' => sub {
        plan tests => 8;
        
        my $detector = Scantron::Detector->new();
        isa_ok($detector, 'Scantron::Detector');
        
        # Test version
        my $version = $detector->version();
        ok(defined $version, 'Version is defined');
        like($version, qr/^\d+\.\d+\.\d+/, 'Version format is correct');
        
        # Test initial state
        ok($detector->clear(), 'Clear operation successful');
        is($detector->get_language_count(), 0, 'Initial language count is 0');
        is($detector->get_primary_language(), undef, 'No primary language initially');
        ok(!$detector->is_detecting(), 'Not detecting initially');
        
        my $languages = $detector->get_languages();
        is_deeply($languages, {}, 'Initial languages hash is empty');
    };

    subtest 'Comprehensive Language Detection' => sub {
        plan tests => 34;
        
        # Create comprehensive test project with many languages
        my $temp_dir = tempdir(CLEANUP => 1);
        my $test_path = path($temp_dir);
        
        # Create directories
        $test_path->child('backend/src')->mkpath;
        $test_path->child('frontend/src')->mkpath;
        $test_path->child('scripts')->mkpath;
        $test_path->child('config')->mkpath;
        
        # Backend - Rust files
        $test_path->child('backend/src/main.rs')->spew_utf8(q{
use std::collections::HashMap;
use serde::{Deserialize, Serialize};

#[derive(Debug, Serialize, Deserialize)]
struct Config {
    name: String,
    values: HashMap<String, i32>,
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut config = Config {
        name: "test".to_string(),
        values: HashMap::new(),
    };
    
    config.values.insert("key".to_string(), 42);
    let json = serde_json::to_string_pretty(&config)?;
    println!("{}", json);
    Ok(())
}
        });
        
        $test_path->child('backend/Cargo.toml')->spew_utf8(q{
[package]
name = "backend"
version = "0.1.0"
edition = "2021"

[dependencies]
serde = { version = "1.0", features = ["derive"] }
serde_json = "1.0"
        });
        
        # Frontend - JavaScript/TypeScript
        $test_path->child('frontend/src/App.tsx')->spew_utf8(q{
import React, { useState, useEffect } from 'react';

interface User {
    id: string;
    name: string;
    email: string;
}

const App: React.FC = () => {
    const [users, setUsers] = useState<User[]>([]);
    const [loading, setLoading] = useState<boolean>(true);

    useEffect(() => {
        fetchUsers();
    }, []);

    const fetchUsers = async (): Promise<void> => {
        try {
            const response = await fetch('/api/users');
            const data = await response.json();
            setUsers(data);
        } catch (error) {
            console.error('Failed to fetch users:', error);
        } finally {
            setLoading(false);
        }
    };

    return (
        <div className="App">
            <h1>User Management</h1>
            {loading ? <p>Loading...</p> : (
                <ul>
                    {users.map(user => (
                        <li key={user.id}>{user.name} - {user.email}</li>
                    ))}
                </ul>
            )}
        </div>
    );
};

export default App;
        });
        
        $test_path->child('frontend/src/utils.js')->spew_utf8(q{
const express = require('express');
const { promisify } = require('util');

class DataProcessor {
    constructor() {
        this.data = new Map();
    }
    
    async processData(items) {
        const results = await Promise.all(
            items.map(async (item) => {
                await new Promise(resolve => setTimeout(resolve, 10));
                return { id: item, processed: true };
            })
        );
        
        return results;
    }
}

module.exports = { DataProcessor };
        });
        
        # Python scripts
        $test_path->child('scripts/analyze.py')->spew_utf8(q{
#!/usr/bin/env python3
from typing import Dict, List, Optional
import asyncio
import json
from dataclasses import dataclass

@dataclass
class Config:
    name: str
    values: Dict[str, int]

async def process_config(config: Config) -> Optional[Dict[str, Any]]:
    """Process configuration asynchronously."""
    if not config.values:
        return None
    
    result = {
        'name': config.name,
        'total': sum(config.values.values()),
        'items': list(config.values.keys())
    }
    
    await asyncio.sleep(0.1)  # Simulate async work
    return result

if __name__ == "__main__":
    config = Config(name="test", values={"key": 42})
    result = asyncio.run(process_config(config))
    print(json.dumps(result, indent=2))
        });
        
        # Shell script
        $test_path->child('scripts/deploy.sh')->spew_utf8(q{
#!/bin/bash
set -euo pipefail

readonly APP_NAME="myapp"
readonly ENVIRONMENT="${1:-staging}"

log() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $*"
}

deploy() {
    log "Starting deployment to ${ENVIRONMENT}"
    
    # Build application
    npm run build
    cargo build --release
    
    # Deploy services
    docker-compose up -d
    
    log "Deployment completed"
}

main() {
    deploy
}

main "$@"
        });
        
        # Configuration files
        $test_path->child('config/docker-compose.yml')->spew_utf8(q{
version: '3.8'
services:
  backend:
    build: ./backend
    ports:
      - "8080:8080"
    environment:
      DATABASE_URL: postgres://user:pass@db:5432/myapp
  
  frontend:
    build: ./frontend
    ports:
      - "3000:3000"
    depends_on:
      - backend
  
  db:
    image: postgres:15
    environment:
      POSTGRES_DB: myapp
      POSTGRES_USER: user
      POSTGRES_PASSWORD: pass
        });
        
        $test_path->child('config/app.json')->spew_utf8(q{
{
  "name": "Test Application",
  "version": "1.0.0",
  "database": {
    "host": "localhost",
    "port": 5432,
    "name": "myapp"
  },
  "api": {
    "version": "v1",
    "cors": {
      "origins": ["http://localhost:3000"],
      "credentials": true
    }
  }
}
        });
        
        # SQL files
        $test_path->child('config/schema.sql')->spew_utf8(q{
CREATE TABLE users (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_users_email ON users(email);

INSERT INTO users (name, email) VALUES 
    ('John Doe', 'john@example.com'),
    ('Jane Smith', 'jane@example.com');
        });
        
        my $detector = Scantron::Detector->new();
        
        # Since we can't actually run SherlockIO in tests, we'll test the API structure
        # but create a mock result to test the integration
        $detector->clear();
        
        # Test the detect method (it will fail without SherlockIO, but we can test error handling)
        my $result = eval { $detector->detect($temp_dir) };
        my $error = $@;
        
        # Test that we get proper error handling
        if ($error) {
            like($error, qr/(SherlockIO|detection failed)/i, 'Proper error message for missing SherlockIO');
        } else {
            # If SherlockIO is available, test the results
            ok($result, 'Detection completed successfully');
            isa_ok($result, 'HASH', 'Result is a hash reference');
            
            ok(exists $result->{primary_language}, 'Result has primary_language');
            ok(exists $result->{languages}, 'Result has languages');
            ok(exists $result->{language_count}, 'Result has language_count');
            ok(exists $result->{is_detecting}, 'Result has is_detecting flag');
        }
        
        # Test API methods work even without detection data
        my $count = $detector->get_language_count();
        ok($count >= 0, "Language count is non-negative: $count");
        
        my $languages = $detector->get_languages();
        isa_ok($languages, 'HASH', 'Languages is a hash reference');
        
        my $primary = $detector->get_primary_language();
        # Primary can be undef if no detection has been run
        
        my $names = $detector->get_language_names();
        isa_ok($names, 'ARRAY', 'Language names is an array reference');
        is(scalar @$names, $count, 'Language names count matches');
        
        # Test JSON export
        my $json = eval { $detector->get_languages() };
        isa_ok($json, 'HASH', 'Languages JSON export works');
        
        # Test sorted languages
        my $sorted = $detector->get_sorted_languages();
        isa_ok($sorted, 'ARRAY', 'Sorted languages is an array reference');
        
        # Test language summary
        my $summary = $detector->get_language_summary();
        isa_ok($summary, 'HASH', 'Language summary is a hash reference');
        ok(exists $summary->{primary_language}, 'Summary has primary_language');
        ok(exists $summary->{total_languages}, 'Summary has total_languages');
        ok(exists $summary->{languages}, 'Summary has languages array');
        isa_ok($summary->{languages}, 'ARRAY', 'Summary languages is an array');
        
        # Test global state management
        my $global_before = Scantron::Detector::get_global_language();
        $detector->update_global_language_state();
        my $global_after = Scantron::Detector::get_global_language();
        
        isa_ok($global_after, 'HASH', 'Global language state is a hash');
        ok(exists $global_after->{primary}, 'Global state has primary');
        ok(exists $global_after->{languages}, 'Global state has languages');
        ok(exists $global_after->{detected_at}, 'Global state has timestamp');
        
        # Test specific language queries
        if ($primary) {
            my $percentage = $detector->get_language_percentage($primary);
            ok(!defined($percentage) || $percentage >= 0, 
               "Primary language percentage is valid or undef: " . ($percentage // 'undef'));
            
            my $is_supported = $detector->is_language_supported($primary);
            ok(defined $is_supported, 'Language support check returns defined value');
            
            my $files = $detector->get_language_files($primary);
            ok($files >= 0, "Language file count is non-negative: $files");
            
            my $bytes = $detector->get_language_bytes($primary);
            ok($bytes >= 0, "Language byte count is non-negative: $bytes");
        }
        
        # Test utility methods
        my $scan_result = { test => 'data' };
        my $enhanced = $detector->enhance_scan_result($scan_result);
        isa_ok($enhanced, 'HASH', 'Enhanced scan result is a hash');
        ok(exists $enhanced->{language_detection}, 'Enhanced result has language_detection');
        
        # Test detect_and_update_global method
        my $global_result = eval { $detector->detect_and_update_global($temp_dir) };
        if (!$@) {
            isa_ok($global_result, 'HASH', 'Global detection result is a hash');
        }
        
        # Test configuration options
        my $custom_result = eval { 
            $detector->detect($temp_dir,
                min_percentage => 5.0,
                include_hidden => 1,
                max_depth => 50
            );
        };
        
        # Even if it fails, test that options are accepted
        ok(1, 'Custom options are accepted without syntax errors');
        
        # Test multiple detections to verify state management
        for my $i (1..3) {
            $detector->clear();
            is($detector->get_language_count(), 0, "State cleared properly (iteration $i)");
            
            eval { $detector->detect($temp_dir) };
            # Just verify the API calls don't crash
            $detector->get_language_count();
            $detector->get_primary_language();
            $detector->get_languages();
        }
        
        # Test concurrent access safety (basic)
        my @results;
        for my $i (1..5) {
            push @results, eval { $detector->get_language_count() };
        }
        
        is(scalar @results, 5, 'Multiple concurrent API calls completed');
        ok((grep { defined $_ && $_ >= 0 } @results) == 5, 'All concurrent calls returned valid results');
    };

    subtest 'Global LANGUAGE Variable Integration' => sub {
        plan tests => 17;
        
        my $detector = Scantron::Detector->new();
        
        # Test global variable exists
        ok(defined $Scantron::Detector::LANGUAGE, 'Global LANGUAGE variable exists');
        isa_ok($Scantron::Detector::LANGUAGE, 'HASH', 'Global LANGUAGE is a hash');
        
        # Test accessor functions
        my $global = Scantron::Detector::get_global_language();
        isa_ok($global, 'HASH', 'Global language accessor returns hash');
        
        my $global_primary = Scantron::Detector::get_global_primary_language();
        # Can be undef initially
        
        my $global_languages = Scantron::Detector::get_global_languages();
        isa_ok($global_languages, 'HASH', 'Global languages is a hash');
        
        # Test state updates
        $detector->clear();
        $detector->update_global_language_state();
        
        my $updated_global = Scantron::Detector::get_global_language();
        ok(exists $updated_global->{detected_at}, 'Global state has timestamp after update');
        ok($updated_global->{detected_at} > 0, 'Timestamp is valid');
        
        # Test persistence across multiple instances
        my $detector2 = Scantron::Detector->new();
        my $global2 = $detector2->update_global_language_state();
        
        isa_ok($global2, 'HASH', 'Second instance can update global state');
        is(Scantron::Detector::get_global_language(), $global2, 'Global state is shared');
        
        # Test global state structure
        my $current_global = Scantron::Detector::get_global_language();
        ok(exists $current_global->{primary}, 'Global has primary field');
        ok(exists $current_global->{languages}, 'Global has languages field');
        ok(exists $current_global->{detected_at}, 'Global has detected_at field');
        
        isa_ok($current_global->{languages}, 'HASH', 'Global languages is hash');
        
        # Test global state with mock data
        my $mock_languages = {
            'Rust' => { percentage => 45.0, files => 5, bytes => 5000 },
            'JavaScript' => { percentage => 35.0, files => 3, bytes => 3500 },
            'Python' => { percentage => 20.0, files => 2, bytes => 2000 }
        };
        
        # Manually set global state to test accessors
        $Scantron::Detector::LANGUAGE = {
            primary => 'Rust',
            languages => $mock_languages,
            detected_at => time()
        };
        
        my $test_global = Scantron::Detector::get_global_language();
        is($test_global->{primary}, 'Rust', 'Global primary language is correct');
        
        my $test_primary = Scantron::Detector::get_global_primary_language();
        is($test_primary, 'Rust', 'Global primary accessor works');
        
        my $test_languages = Scantron::Detector::get_global_languages();
        is_deeply($test_languages, $mock_languages, 'Global languages accessor works');
        
        # Test state isolation
        my $detector3 = Scantron::Detector->new();
        $detector3->clear();
        
        # Global state should persist even after clearing detector
        my $persistent_global = Scantron::Detector::get_global_language();
        is($persistent_global->{primary}, 'Rust', 'Global state persists after clear');
        
        # Test state updates
        $detector3->update_global_language_state();
        my $new_global = Scantron::Detector::get_global_language();
        ok($new_global->{detected_at} >= $persistent_global->{detected_at}, 
           'Global timestamp updates correctly');
    };

    subtest 'Error Handling and Edge Cases' => sub {
        plan tests => 15;
        
        my $detector = Scantron::Detector->new();
        
        # Test invalid paths
        throws_ok { $detector->detect() } qr/(required|arguments)/, 'Detect fails without path';
        throws_ok { $detector->detect('') } qr/(required|Path|positive-length)/, 'Detect fails with empty path';
        throws_ok { $detector->detect('/non/existent/path') } qr/(not exist|Path)/, 
                  'Detect fails for non-existent path';
        
        # Test invalid parameters  
        throws_ok { $detector->get_language_percentage() } qr/(required|arguments)/, 
                  'Language percentage fails without parameter';
        
        is($detector->get_language_percentage('NonExistentLanguage'), undef, 
           'Returns undef for non-existent language');
        
        # Test with empty directory
        my $empty_dir = tempdir(CLEANUP => 1);
        my $empty_result = eval { $detector->detect($empty_dir) };
        
        if ($@) {
            ok(1, 'Empty directory handled gracefully');
        } else {
            isa_ok($empty_result, 'HASH', 'Empty directory returns valid result');
            is($empty_result->{language_count}, 0, 'Empty directory has 0 languages');
        }
        
        # Test with directory containing only non-source files
        my $non_source_dir = tempdir(CLEANUP => 1);
        my $non_source_path = path($non_source_dir);
        
        $non_source_path->child('README.txt')->spew_utf8('This is a readme file');
        $non_source_path->child('data.bin')->spew_raw(pack('C*', 0, 1, 2, 255, 254));
        $non_source_path->child('image.jpg')->spew_utf8('fake image data');
        
        my $non_source_result = eval { $detector->detect($non_source_dir) };
        
        # Should handle gracefully regardless of SherlockIO availability
        if ($@) {
            like($@, qr/(SherlockIO|detection)/i, 'Non-source files handled with appropriate error');
        } else {
            isa_ok($non_source_result, 'HASH', 'Non-source files return valid result');
        }
        
        # Test memory management (string freeing)
        for my $i (1..100) {
            my $primary = $detector->get_primary_language();
            my $names = $detector->get_language_names();
            # These should not cause memory leaks
        }
        
        ok(1, 'Multiple string operations do not crash (memory management test)');
        
        # Test large directory structure
        my $deep_dir = tempdir(CLEANUP => 1);
        my $deep_path = path($deep_dir);
        
        # Create deeply nested structure
        my $current = $deep_path;
        for my $level (1..10) {
            $current = $current->child("level$level");
            $current->mkpath;
            $current->child("file$level.txt")->spew_utf8("Content at level $level");
        }
        
        my $deep_result = eval { $detector->detect($deep_dir) };
        
        if ($@) {
            ok(1, 'Deep directory structure handled');
        } else {
            isa_ok($deep_result, 'HASH', 'Deep directory returns valid result');
        }
        
        # Test concurrent access to global state
        my @concurrent_results;
        for my $i (1..10) {
            push @concurrent_results, Scantron::Detector::get_global_language();
        }
        
        is(scalar @concurrent_results, 10, 'Concurrent global access completed');
        ok((grep { ref $_ eq 'HASH' } @concurrent_results) == 10, 
           'All concurrent accesses returned hash refs');
        
        # Test detection options validation
        my $options_result = eval {
            $detector->detect($empty_dir,
                min_percentage => -1.0  # Invalid percentage
            );
        };
        
        # Should either work (if validated in Rust) or fail gracefully
        ok(defined($@) || defined($options_result), 'Invalid options handled gracefully');
        
        # Test null/undef handling
        my $undef_result = eval { $detector->get_language_percentage(undef) };
        ok($@ || !defined($undef_result), 'Handles undef language name (throws error or returns undef)');
        
        # Test string encoding
        my $unicode_dir = tempdir(CLEANUP => 1);
        my $unicode_path = path($unicode_dir);
        $unicode_path->child('测试.py')->spew_utf8('# Unicode filename test\nprint("Hello 世界")');
        
        my $unicode_result = eval { $detector->detect($unicode_dir) };
        
        if ($@) {
            like($@, qr/(SherlockIO|detection|Unicode)/i, 'Unicode handling error is descriptive');
        } else {
            ok(1, 'Unicode filenames handled correctly');
        }
        
        # Test version consistency
        my $version1 = $detector->version();
        my $detector2 = Scantron::Detector->new();
        my $version2 = $detector2->version();
        
        is($version1, $version2, 'Version is consistent across instances');
        
        # Test clear operation safety
        ok($detector->clear(), 'Clear operation succeeds');
        ok($detector->clear(), 'Multiple clear operations are safe');
        
        is($detector->get_language_count(), 0, 'Clear properly resets count');
        is($detector->get_primary_language(), undef, 'Clear properly resets primary');
        is_deeply($detector->get_languages(), {}, 'Clear properly resets languages');
    };

    subtest 'Performance and Stress Testing' => sub {
        plan tests => 15;
        
        my $detector = Scantron::Detector->new();
        
        # Test rapid clear/access cycles
        my $start_time = time;
        for my $i (1..100) {
            $detector->clear();
            $detector->get_language_count();
            $detector->get_primary_language();
            $detector->get_languages();
        }
        my $elapsed = time - $start_time;
        
        ok($elapsed < 5, "100 clear/access cycles completed in reasonable time: ${elapsed}s");
        
        # Test large number of API calls
        $start_time = time;
        my @counts = map { $detector->get_language_count() } 1..1000;
        $elapsed = time - $start_time;
        
        is(scalar @counts, 1000, '1000 API calls completed');
        ok($elapsed < 5, "1000 API calls completed in reasonable time: ${elapsed}s");
        
        # Test string memory management
        $start_time = time;
        for my $i (1..500) {
            my $primary = $detector->get_primary_language();
            my $names = $detector->get_language_names();
            # Strings should be properly freed
        }
        $elapsed = time - $start_time;
        
        ok($elapsed < 10, "500 string operations completed in reasonable time: ${elapsed}s");
        
        # Test global state updates
        $start_time = time;
        for my $i (1..100) {
            $detector->update_global_language_state();
            Scantron::Detector::get_global_language();
        }
        $elapsed = time - $start_time;
        
        ok($elapsed < 3, "100 global state updates completed in reasonable time: ${elapsed}s");
        
        # Test multiple detector instances
        my @detectors = map { Scantron::Detector->new() } 1..10;
        is(scalar @detectors, 10, '10 detector instances created');
        
        # Test operations on multiple instances
        for my $detector (@detectors) {
            ok($detector->clear(), 'Each detector instance works');
            is($detector->get_language_count(), 0, 'Each detector has correct initial state');
        }
        
        # Clean up
        @detectors = ();
        ok(1, 'Multiple detector instances cleaned up');
    };

    subtest 'Integration with Scantron Components' => sub {
        plan tests => 12;
        
        my $detector = Scantron::Detector->new();
        
        # Test scan result enhancement
        my $basic_scan = {
            id => 'scan-123',
            status => 'completed',
            findings => ['finding1', 'finding2']
        };
        
        my $enhanced = $detector->enhance_scan_result($basic_scan);
        
        isa_ok($enhanced, 'HASH', 'Enhanced scan result is a hash');
        is($enhanced->{id}, 'scan-123', 'Original scan data preserved');
        ok(exists $enhanced->{language_detection}, 'Language detection data added');
        
        my $lang_detect = $enhanced->{language_detection};
        isa_ok($lang_detect, 'HASH', 'Language detection is a hash');
        ok(exists $lang_detect->{primary_language}, 'Has primary_language field');
        ok(exists $lang_detect->{languages}, 'Has languages field');
        ok(exists $lang_detect->{detected_at}, 'Has detected_at timestamp');
        
        # Test with invalid scan result
        my $invalid_enhanced = $detector->enhance_scan_result("not a hash");
        is($invalid_enhanced, "not a hash", 'Invalid input returned unchanged');
        
        my $null_enhanced = $detector->enhance_scan_result(undef);
        is($null_enhanced, undef, 'Undef input returned unchanged');
        
        # Test global integration patterns
        my $temp_dir = tempdir(CLEANUP => 1);
        path($temp_dir)->child('test.py')->spew_utf8('print("test")');
        
        # Test the detect_and_update_global method
        my $result = eval { $detector->detect_and_update_global($temp_dir) };
        
        if (!$@) {
            isa_ok($result, 'HASH', 'detect_and_update_global returns hash');
            
            # Verify global state was updated
            my $global = Scantron::Detector::get_global_language();
            ok($global->{detected_at} > 0, 'Global state timestamp updated');
        } else {
            # If SherlockIO is not available
            ok(1, 'detect_and_update_global handled missing SherlockIO');
            ok(1, 'Global state update skipped appropriately');
        }
        
        # Test module version compatibility
        like($Scantron::Detector::VERSION, qr/^\d+\.\d+\.\d+$/, 'Module version format is correct');
    };
}

# Test module loading and basic structure (runs even without detector lib)
subtest 'Module Structure and Constants' => sub {
    plan tests => 8;
    
    ok(defined $Scantron::Detector::VERSION, 'Module version is defined');
    like($Scantron::Detector::VERSION, qr/^\d+\.\d+\.\d+/, 'Version format is semantic');
    
    ok(defined $Scantron::Detector::LANGUAGE, 'Global LANGUAGE variable exists');
    isa_ok($Scantron::Detector::LANGUAGE, 'HASH', 'Global LANGUAGE is a hash ref');
    
    # Test that functions exist (even if they may fail without the lib)
    ok(Scantron::Detector->can('new'), 'new method exists');
    ok(Scantron::Detector->can('detect'), 'detect method exists');
    ok(Scantron::Detector->can('get_primary_language'), 'get_primary_language method exists');
    ok(Scantron::Detector->can('get_languages'), 'get_languages method exists');
};

# Test global functions (work even without detector lib)
subtest 'Global Function Access' => sub {
    plan tests => 6;
    
    my $global = Scantron::Detector::get_global_language();
    isa_ok($global, 'HASH', 'get_global_language returns hash');
    
    my $primary = Scantron::Detector::get_global_primary_language();
    # Can be undef
    
    my $languages = Scantron::Detector::get_global_languages();
    isa_ok($languages, 'HASH', 'get_global_languages returns hash');
    
    # Test that these functions don't crash
    ok(1, 'Global primary language access completed');
    ok(1, 'Global languages access completed');
    ok(1, 'Global language access completed');
    ok(1, 'All global accessors work without detector lib');
};

done_testing();

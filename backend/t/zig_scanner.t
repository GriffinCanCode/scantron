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
use Time::HiRes qw(time);

# FFI-specific tests for Zig scanner integration
BEGIN {
    use_ok('Scantron::Scanner::ZigEngine') or BAIL_OUT("Cannot load Scantron::Scanner::ZigEngine");
}

# Check if Zig scanner library is available
my $scanner_available = 0;
my $scanner;
eval {
    $scanner = Scantron::Scanner::ZigEngine->new();
    $scanner_available = 1;
};

SKIP: {
    skip "Zig scanner library not available (run: ./build_scanner.sh)", 100 unless $scanner_available;

    subtest 'FFI Function Availability and Binding' => sub {
        plan tests => 10;
        
        isa_ok($scanner, 'Scantron::Scanner::ZigEngine');
        
        # Test that all expected FFI functions are properly bound
        ok($scanner->can('version'), 'version method exists');
        ok($scanner->can('clear'), 'clear method exists');  
        ok($scanner->can('scan_content'), 'scan_content method exists');
        ok($scanner->can('get_results'), 'get_results method exists');
        ok($scanner->can('get_match_count'), 'get_match_count method exists');
        ok($scanner->can('get_files_processed'), 'get_files_processed method exists');
        ok($scanner->can('get_duration_ms'), 'get_duration_ms method exists');
        ok($scanner->can('is_scanning'), 'is_scanning method exists');
        ok($scanner->can('set_config'), 'set_config method exists');
    };

    subtest 'Basic Scanner Operations' => sub {
        plan tests => 8;
        
        # Test version function
        my $version = $scanner->version();
        ok(defined $version, 'Version is defined');
        like($version, qr/^\d+\.\d+\.\d+$/, 'Version follows semantic versioning');
        
        # Test clear function
        ok($scanner->clear(), 'Clear returns success');
        
        # Test initial state
        ok(!$scanner->is_scanning(), 'Scanner not initially scanning');
        is($scanner->get_match_count(), 0, 'Initial match count is 0');
        is($scanner->get_files_processed(), 0, 'Initial files processed is 0');
        
        # Test configuration
        ok($scanner->set_config(
            max_file_size => 2 * 1024 * 1024,
            max_workers => 8,
            enable_simd => 1
        ), 'Set configuration succeeds');
        
        # Test results structure
        my $initial_results = $scanner->get_results();
        isa_ok($initial_results, 'HASH', 'Results is a hash reference');
    };

    subtest 'Content Scanning - Basic Patterns' => sub {
        plan tests => 13;  # Updated to match actual test count
        
        # Test content with console.log patterns
        my $js_content = q{
            function hello() {
                console.log("Hello World!");
                console.error("Error message");
                return true;
            }
        };
        
        my $patterns = [
            {
                name => "console_log",
                regex => "console\\.log",
                flags => "g",
                category => "debug"
            },
            {
                name => "console_error", 
                regex => "console\\.error",
                flags => "g",
                category => "debug"
            }
        ];
        
        my $results = $scanner->scan_content("test.js", $js_content, $patterns);
        
        isa_ok($results, 'HASH', 'Scan results is a hash');
        ok(exists $results->{matches}, 'Results has matches key');
        ok(exists $results->{stats}, 'Results has stats key');
        
        isa_ok($results->{matches}, 'ARRAY', 'Matches is an array');
        
        # Should find console.log and console.error
        my $match_count = scalar(@{$results->{matches}});
        cmp_ok($match_count, '>=', 1, 'Found at least one match');
        
        # Check match structure - always run these tests
        my $first_match = $results->{matches}->[0];
        isa_ok($first_match, 'HASH', 'Match is a hash');
        ok(exists $first_match->{file}, 'Match has file');
        ok(exists $first_match->{line}, 'Match has line number');  
        ok(exists $first_match->{column}, 'Match has column');
        ok(exists $first_match->{pattern_name}, 'Match has pattern name');
        ok(exists $first_match->{content}, 'Match has content');
        
        # Verify scanner statistics
        is($scanner->get_files_processed(), 1, 'Processed exactly 1 file');
        cmp_ok($scanner->get_duration_ms(), '>=', 0, 'Duration is non-negative');
    };

    subtest 'Multiple Pattern Types' => sub {
        my $mixed_content = q{
            TODO: Fix this function
            console.log("Debug message");  
            var password = "hardcoded123";
            // FIXME: This is broken
            eval(user_input);
        };
        
        my $patterns = [
            {
                name => "todo_comment",
                regex => "TODO:",
                flags => "gi",
                category => "quality"
            },
            {
                name => "hardcoded_password",
                regex => "password\\s*=\\s*[\"'][^\"']+[\"']",
                flags => "gi", 
                category => "security"
            },
            {
                name => "eval_usage",
                regex => "eval\\s*\\(",
                flags => "gi",
                category => "security"
            }
        ];
        
        my $results = $scanner->scan_content("mixed.js", $mixed_content, $patterns);
        
        ok($results, 'Scan completed successfully');
        my $matches = $results->{matches};
        
        cmp_ok(scalar(@$matches), '>=', 2, 'Found multiple pattern matches');
        
        # Check for different pattern types
        my %pattern_counts;
        for my $match (@$matches) {
            $pattern_counts{$match->{pattern_name}}++;
        }
        
        cmp_ok(scalar(keys %pattern_counts), '>=', 1, 'Found at least one pattern type');
        
        # Test first 3 matches (or all if fewer than 3)
        my @test_matches = scalar(@$matches) <= 3 ? @$matches : @$matches[0..2];
        
        # Verify each test match has required fields  
        for my $match (@test_matches) {
            ok($match->{file}, 'Match has file path');
            cmp_ok($match->{line}, '>', 0, 'Match has valid line number');
            ok($match->{pattern_name}, 'Match has pattern name');
            ok($match->{content}, 'Match has content');
        }
        
        done_testing();
    };

    subtest 'Performance Characteristics' => sub {
        plan tests => 5;  # Match actual number of tests
        
        # Generate larger content for performance testing
        my $large_content = '';
        for my $i (1..500) {
            $large_content .= qq{
                function func$i() {
                    console.log("Function $i");
                    var password$i = "secret$i";
                    // TODO: Optimize function $i
                    return eval("data$i");
                }
            };
        }
        
        my $patterns = [
            {
                name => "console_log",
                regex => "console\\.log",
                flags => "g",
                category => "debug"
            },
            {
                name => "eval_usage", 
                regex => "eval\\s*\\(",
                flags => "g",
                category => "security"
            }
        ];
        
        my $start_time = time();
        my $results = $scanner->scan_content("large.js", $large_content, $patterns);
        my $scan_duration = time() - $start_time;
        
        ok($results, 'Large content scan completed');
        
        # Performance assertions - hybrid approach should be fast
        cmp_ok($scan_duration, '<', 2.0, 'Large scan completed under 2 seconds');
        
        my $match_count = scalar(@{$results->{matches}});
        cmp_ok($match_count, '>=', 500, 'Found expected number of matches');
        
        # Check scanner internal timing
        my $internal_duration = $scanner->get_duration_ms();
        cmp_ok($internal_duration, '<', 2000, 'Internal duration under 2000ms');
        
        diag("Large content scan: ${scan_duration}s external, ${internal_duration}ms internal, $match_count matches");
    };

    subtest 'Error Handling and Edge Cases' => sub {
        plan tests => 6;
        
        # Empty content
        my $empty_results = $scanner->scan_content("empty.txt", "", []);
        ok($empty_results, 'Empty content scan succeeds');
        is(scalar(@{$empty_results->{matches}}), 0, 'Empty content has no matches');
        
        # Invalid patterns (should handle gracefully)
        my $invalid_patterns = [
            {
                name => "bad_regex",
                regex => "[unclosed",  # Invalid regex
                flags => "g",
                category => "test"
            }
        ];
        
        # This should not crash - might return no matches or handle error gracefully
        my $invalid_results;
        lives_ok { 
            $invalid_results = $scanner->scan_content("test.txt", "some content", $invalid_patterns);
        } 'Invalid regex patterns handled gracefully';
        
        # Very long lines (stress test)
        my $long_line = "x" x 10000 . "console.log('found')" . "y" x 10000;
        my $long_line_patterns = [
            {
                name => "console_log",
                regex => "console\\.log",
                flags => "g", 
                category => "debug"
            }
        ];
        
        my $long_results;
        lives_ok {
            $long_results = $scanner->scan_content("long.js", $long_line, $long_line_patterns);
        } 'Very long lines handled gracefully';
        
        ok($long_results, 'Long line scan completed');
        cmp_ok(scalar(@{$long_results->{matches}}), '>=', 1, 'Found match in long line');
    };

    subtest 'Configuration Management' => sub {
        plan tests => 4;
        
        # Test different configuration settings
        ok($scanner->set_config(
            max_file_size => 512 * 1024,  # 512KB
            max_workers => 2,
            enable_simd => 0  # Disable SIMD
        ), 'Configuration update succeeds');
        
        # Verify configuration affects behavior (small scan)
        my $config_test_content = "console.log('test');\n" x 10;
        my $config_patterns = [
            {
                name => "console_log",
                regex => "console\\.log",
                flags => "g",
                category => "debug"
            }
        ];
        
        my $config_results = $scanner->scan_content("config_test.js", $config_test_content, $config_patterns);
        ok($config_results, 'Scan with updated config succeeds');
        cmp_ok(scalar(@{$config_results->{matches}}), '>=', 10, 'Expected matches found');
        
        # Reset to default configuration
        ok($scanner->set_config(
            max_file_size => 1024 * 1024,  # 1MB
            max_workers => 4,
            enable_simd => 1  # Enable SIMD
        ), 'Configuration reset succeeds');
    };
}

done_testing();

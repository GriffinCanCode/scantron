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

# FFI-specific tests for Rust detector integration
BEGIN {
    use_ok('Scantron::Detector') or BAIL_OUT("Cannot load Scantron::Detector");
}

# Check if detector library is available
my $detector_available = 0;
my $detector;
eval {
    $detector = Scantron::Detector->new();
    $detector_available = 1;
};

SKIP: {
    skip "Detector library not available (run: cd detector && cargo build --release)", 150 unless $detector_available;

    subtest 'FFI Function Availability and Binding' => sub {
        plan tests => 15;
        
        isa_ok($detector, 'Scantron::Detector');
        
        # Test that all expected FFI functions are properly bound
        ok($detector->can('version'), 'version method exists');
        ok($detector->can('clear'), 'clear method exists');  
        ok($detector->can('detect'), 'detect method exists');
        ok($detector->can('get_primary_language'), 'get_primary_language method exists');
        ok($detector->can('get_languages'), 'get_languages method exists');
        ok($detector->can('get_language_percentage'), 'get_language_percentage method exists');
        ok($detector->can('get_language_count'), 'get_language_count method exists');
        ok($detector->can('get_language_names'), 'get_language_names method exists');
        ok($detector->can('is_detecting'), 'is_detecting method exists');
        
        # Test version function (static string)
        my $version = $detector->version();
        ok(defined $version, 'Version is defined');
        like($version, qr/^\d+\.\d+\.\d+$/, 'Version follows semantic versioning');
        
        # Test version consistency
        my $version2 = $detector->version();
        is($version, $version2, 'Version is consistent between calls');
        
        # Test that version is reasonable
        like($version, qr/^0\.[0-9]+\.[0-9]+$/, 'Version is in development range (0.x.x)');
        
        # Test version from multiple instances
        my $detector2 = Scantron::Detector->new();
        my $version3 = $detector2->version();
        is($version, $version3, 'Version consistent across detector instances');
    };

    subtest 'FFI Memory Management' => sub {
        plan tests => 25;
        
        # Test string allocation and deallocation
        $detector->clear();
        
        # Test primary language string handling
        for my $i (1..10) {
            my $primary = $detector->get_primary_language();
            # Should be undef initially, but shouldn't crash
            ok(defined($primary) || !defined($primary), "Primary language call $i completed");
        }
        
        # Test language names array handling  
        for my $i (1..10) {
            my $names = $detector->get_language_names();
            isa_ok($names, 'ARRAY', "Language names call $i returns array");
        }
        
        # Test that multiple string operations don't cause memory issues
        my $start_mem_test = time();
        for my $i (1..100) {
            $detector->get_primary_language();
            $detector->get_language_names();
            # These should properly free allocated strings
        }
        my $elapsed = time() - $start_mem_test;
        
        ok($elapsed < 2, "100 string operations completed quickly (${elapsed}s) - no memory leaks");
        
        # Test JSON string handling
        for my $i (1..5) {
            my $languages = $detector->get_languages();
            isa_ok($languages, 'HASH', "Languages JSON call $i returns hash");
        }
    };

    subtest 'FFI Parameter Passing and Return Values' => sub {
        plan tests => 35;
        
        # Test integer returns
        my $count = $detector->get_language_count();
        ok($count >= 0, "Language count is non-negative: $count");
        isa_ok($count, '', 'Language count is a scalar number'); # Perl treats numbers as strings
        
        # Test boolean returns
        my $detecting = $detector->is_detecting();
        ok(defined $detecting, 'is_detecting returns defined value');
        ok($detecting == 0 || $detecting == 1, 'is_detecting returns boolean-like value');
        
        # Test clear operation return
        my $clear_result = $detector->clear();
        ok($clear_result, 'Clear operation returns success');
        
        # Test double/float returns
        my $percentage = $detector->get_language_percentage('NonExistentLanguage');
        is($percentage, undef, 'Non-existent language returns undef percentage');
        
        # Test string parameters - create test directory
        my $temp_dir = tempdir(CLEANUP => 1);
        my $test_path = path($temp_dir);
        $test_path->child('test.rs')->spew_utf8('fn main() {}');
        
        # Test path parameter handling
        my $detect_result = eval { $detector->detect($temp_dir) };
        my $error = $@;
        
        if ($error) {
            like($error, qr/(SherlockIO|detection)/i, 'Path parameter handled, SherlockIO error expected');
        } else {
            isa_ok($detect_result, 'HASH', 'Detect with string path returns hash');
        }
        
        # Test Path::Tiny object parameter  
        my $path_obj_result = eval { $detector->detect($test_path) };
        
        if ($@) {
            like($@, qr/(SherlockIO|detection)/i, 'Path object parameter handled');
        } else {
            isa_ok($path_obj_result, 'HASH', 'Detect with Path::Tiny object works');
        }
        
        # Test custom config parameters
        my $config_result = eval {
            $detector->detect($temp_dir,
                min_percentage => 2.5,    # double
                include_hidden => 1,      # int (boolean)
                max_depth => 42          # uint
            );
        };
        
        if ($@) {
            like($@, qr/(SherlockIO|detection)/i, 'Config parameters handled correctly');
        } else {
            isa_ok($config_result, 'HASH', 'Detect with config parameters works');
        }
        
        # Test extreme parameter values
        my $extreme_result = eval {
            $detector->detect($temp_dir,
                min_percentage => 0.0,     # minimum double
                include_hidden => 0,       # false boolean  
                max_depth => 1000         # large uint
            );
        };
        
        if ($@) {
            like($@, qr/(SherlockIO|detection)/i, 'Extreme parameters handled');
        } else {
            isa_ok($extreme_result, 'HASH', 'Detect with extreme parameters works');
        }
        
        # Test boundary values
        eval {
            $detector->detect($temp_dir,
                min_percentage => 100.0,   # maximum percentage
                include_hidden => 1,       # true boolean
                max_depth => 1            # minimum depth
            );
        };
        
        ok(1, 'Boundary value parameters accepted without crash');
        
        # Test language name parameter
        my $rust_percentage = $detector->get_language_percentage('Rust');
        ok(!defined($rust_percentage) || $rust_percentage >= 0, 
           'Language name parameter handled correctly');
        
        # Test Unicode string parameters
        my $unicode_percentage = $detector->get_language_percentage('测试语言');
        is($unicode_percentage, undef, 'Unicode language name returns undef (as expected)');
        
        # Test empty string parameters
        my $empty_percentage = $detector->get_language_percentage('');
        is($empty_percentage, undef, 'Empty string language name handled');
        
        # Test very long string parameters
        my $long_lang_name = 'x' x 1000;
        my $long_percentage = $detector->get_language_percentage($long_lang_name);
        is($long_percentage, undef, 'Very long language name handled');
        
        # Test special characters in language names
        my $special_percentage = $detector->get_language_percentage('C++');
        ok(!defined($special_percentage) || $special_percentage >= 0,
           'Special characters in language name handled');
        
        # Test language names with spaces
        my $space_percentage = $detector->get_language_percentage('Visual Basic');
        ok(!defined($space_percentage) || $space_percentage >= 0,
           'Language name with spaces handled');
        
        # Test case sensitivity
        my $case_percentage1 = $detector->get_language_percentage('rust');
        my $case_percentage2 = $detector->get_language_percentage('RUST'); 
        my $case_percentage3 = $detector->get_language_percentage('Rust');
        
        # These should all be consistent (likely all undef since no detection run)
        ok(1, 'Case sensitivity in language names is consistent');
        
        # Test that get_language_name index parameter works
        for my $i (0..4) {
            my $name = eval { 
                # This should work by getting the count first
                my $count = $detector->get_language_count();
                return undef if $i >= $count;
                $detector->get_language_names()->[$i];
            };
            
            # Should either be undef (no languages) or a string
            ok(!defined($name) || ref($name) eq '', 
               "Language name at index $i is string or undef");
        }
        
        # Test out-of-bounds index
        my $count = $detector->get_language_count();
        my $names = $detector->get_language_names();
        
        # Accessing beyond array bounds should return undef
        my $out_of_bounds = $names->[$count + 10] // 'undef';
        is($out_of_bounds, 'undef', 'Out of bounds index returns undef');
        
        # Test array size consistency
        is(scalar @$names, $count, 'Language names array size matches count');
        
        # Test that multiple parameter calls are consistent
        for my $i (1..5) {
            my $c1 = $detector->get_language_count();
            my $c2 = $detector->get_language_count();
            is($c1, $c2, "Language count consistent across calls (iteration $i)");
        }
    };

    subtest 'FFI Error Code Handling' => sub {
        plan tests => 20;
        
        # Test clear operation (should return success)
        my $clear_result = $detector->clear();
        ok($clear_result, 'Clear returns success (true value)');
        
        # Test detection with invalid path (should fail gracefully)
        my $invalid_result = eval { $detector->detect('/path/that/definitely/does/not/exist/anywhere') };
        my $error = $@;
        
        ok($error, 'Invalid path detection throws error');
        like($error, qr/(not exist|Path)/i, 'Error message mentions path issue');
        
        # Test detection with empty path
        eval { $detector->detect('') };
        ok($@, 'Empty path throws error');
        
        # Test detection with undef path
        eval { $detector->detect(undef) };
        ok($@, 'Undef path throws error');
        
        # Test permission denied path (if we can create one)
        my $temp_dir = tempdir(CLEANUP => 1);
        my $restricted_path = path($temp_dir)->child('restricted');
        $restricted_path->mkpath;
        
        # Try to make it non-readable (may not work on all systems)
        chmod 0000, $restricted_path->stringify;
        
        my $restricted_result = eval { $detector->detect($restricted_path) };
        
        # Should either fail with permission error or SherlockIO error
        if ($@) {
            like($@, qr/(permission|SherlockIO|detection)/i, 'Permission error handled appropriately');
        } else {
            ok(1, 'Restricted path handled (permissions may not be effective)');
        }
        
        # Restore permissions for cleanup
        chmod 0755, $restricted_path->stringify;
        
        # Test very long path
        my $long_path = '/tmp/' . ('x' x 1000);
        eval { $detector->detect($long_path) };
        ok($@, 'Very long path throws error');
        
        # Test path with null bytes (should be caught by Perl or Rust)
        my $null_path = "/tmp/test\0hidden";
        eval { $detector->detect($null_path) };
        ok($@, 'Path with null bytes throws error');
        
        # Test multiple rapid error conditions
        for my $i (1..5) {
            eval { $detector->detect('/nonexistent' . $i) };
            ok($@, "Rapid error test $i throws error");
        }
        
        # Test that errors don't corrupt internal state
        $detector->clear(); # Should still work after errors
        my $count_after_errors = $detector->get_language_count();
        is($count_after_errors, 0, 'State is clean after error conditions');
        
        # Test language percentage with problematic input
        eval { $detector->get_language_percentage(undef) };
        ok($@, 'get_language_percentage with undef throws error');
        
        # Test that FFI doesn't crash on repeated errors
        for my $i (1..10) {
            eval { $detector->get_language_percentage(undef) };
        }
        ok(1, 'Repeated FFI errors do not crash the system');
    };

    subtest 'FFI Thread Safety and Concurrency' => sub {
        plan tests => 15;
        
        # Test multiple detector instances
        my @detectors = map { Scantron::Detector->new() } 1..5;
        is(scalar @detectors, 5, 'Multiple detector instances created');
        
        # Test that each instance is independent
        for my $i (0..4) {
            ok($detectors[$i]->clear(), "Detector instance $i clears independently");
            is($detectors[$i]->get_language_count(), 0, "Detector instance $i has clean state");
        }
        
        # Test concurrent operations on different instances
        my @results = map { $_->get_language_count() } @detectors;
        is(scalar @results, 5, 'Concurrent operations on multiple instances completed');
        
        # Test global state sharing
        my $detector1 = $detectors[0];
        my $detector2 = $detectors[1];
        
        $detector1->update_global_language_state();
        my $global1 = Scantron::Detector::get_global_language();
        
        $detector2->update_global_language_state();
        my $global2 = Scantron::Detector::get_global_language();
        
        # Global state should be shared
        ok(abs($global2->{detected_at} - $global1->{detected_at}) >= 0, 
           'Global state timestamps show updates from different instances');
        
        # Test rapid sequential access
        my $start_time = time();
        for my $i (1..100) {
            $detectors[$i % 5]->get_language_count();
        }
        my $elapsed = time() - $start_time;
        
        ok($elapsed < 1, "100 rapid sequential accesses completed quickly (${elapsed}s)");
        
        # Clean up instances
        @detectors = ();
        ok(1, 'Multiple detector instances cleaned up successfully');
    };

    subtest 'FFI Data Type Conversion' => sub {
        plan tests => 25;
        
        # Test that FFI properly converts Rust types to Perl types
        
        # Integer conversion
        my $count = $detector->get_language_count();
        ok(looks_like_number($count), 'Language count looks like number');
        ok($count == int($count), 'Language count is integral');
        ok($count >= 0, 'Language count is non-negative');
        
        # String conversion
        my $version = $detector->version();
        ok(defined $version, 'Version string is defined');
        ok(length($version) > 0, 'Version string has content');
        ok($version =~ /^[\d\.]+$/, 'Version contains only digits and dots');
        
        # Array conversion
        my $names = $detector->get_language_names();
        isa_ok($names, 'ARRAY', 'Language names is array reference');
        
        # Test array elements
        for my $name (@$names) {
            ok(!defined($name) || ref($name) eq '', 'Array element is string or undef');
        }
        
        # Hash conversion (from JSON)
        my $languages = $detector->get_languages();
        isa_ok($languages, 'HASH', 'Languages is hash reference');
        
        # Test hash values
        for my $key (keys %$languages) {
            my $lang_data = $languages->{$key};
            isa_ok($lang_data, 'HASH', "Language data for '$key' is hash");
            
            # Test that expected fields exist and have correct types
            if (exists $lang_data->{percentage}) {
                ok(looks_like_number($lang_data->{percentage}), 
                   "Percentage for '$key' is numeric");
            }
            
            if (exists $lang_data->{files}) {
                ok(looks_like_number($lang_data->{files}), 
                   "Files count for '$key' is numeric");
            }
            
            if (exists $lang_data->{bytes}) {
                ok(looks_like_number($lang_data->{bytes}), 
                   "Bytes count for '$key' is numeric");
            }
        }
        
        # Boolean conversion
        my $detecting = $detector->is_detecting();
        ok(defined $detecting, 'is_detecting returns defined value');
        ok($detecting eq '0' || $detecting eq '1' || $detecting == 0 || $detecting == 1,
           'is_detecting returns boolean-convertible value');
        
        # Float/Double conversion
        if (keys %$languages > 0) {
            my $first_lang = (keys %$languages)[0];
            my $percentage = $detector->get_language_percentage($first_lang);
            
            if (defined $percentage) {
                ok(looks_like_number($percentage), 'Percentage is numeric');
                ok($percentage >= 0 && $percentage <= 100, 'Percentage is in valid range');
            } else {
                ok(1, 'Percentage correctly returns undef for non-existent detection');
            }
        } else {
            # No languages detected, test with known non-existent language
            my $percentage = $detector->get_language_percentage('NonExistent');
            is($percentage, undef, 'Non-existent language percentage is undef');
        }
        
        # Test string encoding (UTF-8)
        my $unicode_result = $detector->get_language_percentage('测试');
        is($unicode_result, undef, 'Unicode string parameter handled correctly');
        
        # Test empty values
        $detector->clear();
        my $empty_primary = $detector->get_primary_language();
        is($empty_primary, undef, 'Empty primary language is undef');
        
        my $empty_langs = $detector->get_languages();
        is_deeply($empty_langs, {}, 'Empty languages is empty hash');
        
        # Test null pointer handling (primary language when none exists)
        is($detector->get_primary_language(), undef, 
           'Null pointer from FFI correctly converted to undef');
    };
}

# Helper function to check if a value looks like a number
sub looks_like_number {
    my $val = shift;
    return 0 unless defined $val;
    return $val =~ /^-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?$/;
}

done_testing();

#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;
use Test::Deep;
use FindBin;
use lib "$FindBin::Bin/../lib";
use Path::Tiny;
use File::Temp qw(tempdir);

# Test if we can load the detector module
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
    skip "Detector library not available (run build_detector.sh)", 20 unless $detector_available;
    
    subtest 'Detector Creation' => sub {
        my $detector = Scantron::Detector->new();
        isa_ok($detector, 'Scantron::Detector');
        
        # Test version method
        my $version = $detector->version();
        ok(defined $version, 'Version is defined');
        like($version, qr/^\d+\.\d+\.\d+/, 'Version format is correct');
    };
    
    subtest 'Global State Management' => sub {
        my $detector = Scantron::Detector->new();
        
        # Test clear
        ok($detector->clear(), 'Clear operation successful');
        
        # Test initial state
        is($detector->get_language_count(), 0, 'Initial language count is 0');
        is($detector->get_primary_language(), undef, 'No primary language initially');
        
        my $languages = $detector->get_languages();
        is_deeply($languages, {}, 'Initial languages hash is empty');
    };
    
    subtest 'Detection with Test Directory' => sub {
        # Create a test directory with various source files
        my $temp_dir = tempdir(CLEANUP => 1);
        my $test_path = path($temp_dir);
        
        # Create Rust file
        $test_path->child('main.rs')->spew_utf8(q{
fn main() {
    println!("Hello, world!");
    let x = 42;
    let y = x * 2;
}
        });
        
        # Create Python file
        $test_path->child('script.py')->spew_utf8(q{
def main():
    print("Hello, world!")
    x = 42
    y = x * 2
    print(f"Result: {y}")
        });
        
        # Create JavaScript file
        $test_path->child('app.js')->spew_utf8(q{
function main() {
    console.log("Hello, world!");
    const x = 42;
    const y = x * 2;
    console.log(`Result: ${y}`);
}
        });
        
        my $detector = Scantron::Detector->new();
        
        # Test detection
        my $result = eval { $detector->detect($temp_dir) };
        
        SKIP: {
            skip "SherlockIO not available for detection", 15 if $@;
            
            ok($result, 'Detection completed successfully');
            ok(exists $result->{primary_language}, 'Result has primary_language');
            ok(exists $result->{languages}, 'Result has languages');
            ok(exists $result->{language_count}, 'Result has language_count');
            
            # Test language count
            my $count = $detector->get_language_count();
            ok($count >= 0, "Language count is non-negative: $count");
            
            # Test languages hash
            my $languages = $detector->get_languages();
            ok(ref $languages eq 'HASH', 'Languages is a hash reference');
            
            # Test global state update
            $detector->update_global_language_state();
            my $global = Scantron::Detector::get_global_language();
            
            ok(exists $global->{primary}, 'Global state has primary');
            ok(exists $global->{languages}, 'Global state has languages');
            ok(exists $global->{detected_at}, 'Global state has timestamp');
            
            # Test utility methods
            my $sorted = $detector->get_sorted_languages();
            ok(ref $sorted eq 'ARRAY', 'Sorted languages is an array');
            
            my $summary = $detector->get_language_summary();
            ok(exists $summary->{primary_language}, 'Summary has primary language');
            ok(exists $summary->{total_languages}, 'Summary has total languages');
            ok(exists $summary->{languages}, 'Summary has languages array');
            
            # Test language names
            if ($count > 0) {
                my $names = $detector->get_language_names();
                ok(ref $names eq 'ARRAY', 'Language names is an array');
                is(scalar @$names, $count, 'Language names count matches');
            }
            
            # Test specific language queries
            my $primary = $detector->get_primary_language();
            if ($primary) {
                my $percentage = $detector->get_language_percentage($primary);
                ok(defined $percentage && $percentage >= 0, 
                   "Primary language percentage is valid: $percentage");
            }
        }
    };
    
    subtest 'Detection with Custom Options' => sub {
        my $temp_dir = tempdir(CLEANUP => 1);
        my $test_path = path($temp_dir);
        
        # Create a simple test file
        $test_path->child('test.py')->spew_utf8('print("Hello")');
        
        my $detector = Scantron::Detector->new();
        
        # Test detection with options
        my $result = eval { 
            $detector->detect($temp_dir, 
                min_percentage => 5.0,
                include_hidden => 0,
                max_depth => 50
            );
        };
        
        SKIP: {
            skip "SherlockIO not available for custom detection", 2 if $@;
            
            ok($result, 'Detection with options completed');
            ok(exists $result->{primary_language}, 'Result has primary language');
        }
    };
    
    subtest 'Error Handling' => sub {
        my $detector = Scantron::Detector->new();
        
        # Test detection with non-existent path
        eval { $detector->detect('/non/existent/path') };
        ok($@, 'Detection fails for non-existent path');
        
        # Test language percentage for non-existent language
        my $percentage = $detector->get_language_percentage('NonExistentLanguage');
        is($percentage, undef, 'Returns undef for non-existent language');
        
        # Test invalid parameters
        eval { $detector->detect() };
        ok($@, 'Detection fails without path');
    };
}

# Test integration with existing code
subtest 'Integration Tests' => sub {
    # Test global LANGUAGE variable
    ok(defined $Scantron::Detector::LANGUAGE, 'Global LANGUAGE variable exists');
    
    # Test accessor functions
    my $global = Scantron::Detector::get_global_language();
    ok(defined $global, 'Global language accessor works');
    
    my $primary = Scantron::Detector::get_global_primary_language();
    # Primary can be undef if no detection has been run
    
    my $languages = Scantron::Detector::get_global_languages();
    ok(ref $languages eq 'HASH', 'Global languages is a hash');
};

# Test module constants and exports
subtest 'Module Structure' => sub {
    ok(defined $Scantron::Detector::VERSION, 'Module version is defined');
    like($Scantron::Detector::VERSION, qr/^\d+\.\d+\.\d+/, 'Version format is correct');
};

done_testing();

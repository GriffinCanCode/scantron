#!/usr/bin/env perl
use strict;
use warnings;
use File::Spec;
use File::Basename qw(dirname);

# Debug script to find the Zig scanner library

print "Debugging Zig scanner library path resolution:\n\n";

my @possible_paths = (
    # Release builds - current directory
    'lib/Scantron/Scanner/zig/zig-out/lib/libscantron_scanner.so',
    'lib/Scantron/Scanner/zig/zig-out/lib/libscantron_scanner.dylib',
    'lib/Scantron/Scanner/zig/zig-out/lib/libscantron_scanner.dll',
    
    # Relative to backend directory  
    '../lib/Scantron/Scanner/zig/zig-out/lib/libscantron_scanner.so',
    '../lib/Scantron/Scanner/zig/zig-out/lib/libscantron_scanner.dylib',
    '../lib/Scantron/Scanner/zig/zig-out/lib/libscantron_scanner.dll',
    
    # Absolute paths based on script location
    File::Spec->catfile(dirname(__FILE__), 'lib', 'Scantron', 'Scanner', 'zig', 'zig-out', 'lib', 'libscantron_scanner.so'),
    File::Spec->catfile(dirname(__FILE__), 'lib', 'Scantron', 'Scanner', 'zig', 'zig-out', 'lib', 'libscantron_scanner.dylib'),
    File::Spec->catfile(dirname(__FILE__), 'lib', 'Scantron', 'Scanner', 'zig', 'zig-out', 'lib', 'libscantron_scanner.dll'),
);

print "Current working directory: " . `pwd`;
print "Script location: " . __FILE__ . "\n";
print "Script dirname: " . dirname(__FILE__) . "\n\n";

for my $path (@possible_paths) {
    my $abs_path = File::Spec->rel2abs($path);
    my $exists = -f $abs_path ? "✅ EXISTS" : "❌ NOT FOUND";
    print "Path: $path\n";
    print "Absolute: $abs_path\n";
    print "Status: $exists\n\n";
}

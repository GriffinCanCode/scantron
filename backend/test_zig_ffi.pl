#!/usr/bin/env perl
use strict;
use warnings;
use FFI::Platypus;

# Direct FFI test for Zig scanner
my $lib_path = '/Users/griffinstrier/projects/scantron/backend/zig-scripts/zig-out/lib/libscantron_scanner.dylib';

print "Testing direct FFI with Zig scanner library...\n";
print "Library path: $lib_path\n";

if (!-f $lib_path) {
    die "Library file not found: $lib_path\n";
}

eval {
    my $ffi = FFI::Platypus->new( api => 2 );
    $ffi->lib($lib_path);
    
    # Try to attach a simple function
    $ffi->attach( scanner_version => [] => 'string' );
    
    print "✅ FFI library loaded successfully!\n";
    
    my $version = $ffi->scanner_version();
    print "Scanner version: $version\n";
    
} or do {
    print "❌ FFI Error: $@\n";
};

print "\nTesting module loading...\n";
eval {
    require lib;
    lib->import("../lib");
    require 'Scantron/Scanner/ZigEngine.pm';
    print "✅ Module loaded successfully!\n";
} or do {
    print "❌ Module load error: $@\n";
};

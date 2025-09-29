#!/usr/bin/env perl
use strict;
use warnings;
use FFI::Platypus;

# Test direct FFI loading
use File::Spec;
my $lib_path = File::Spec->rel2abs('lib/Scantron/Scanner/zig/zig-out/lib/libscantron_scanner.dylib');

print "Testing direct FFI loading...\n";
print "Library: $lib_path\n";

my $ffi = FFI::Platypus->new( api => 2 );
$ffi->lib($lib_path);

print "Library loaded successfully!\n";

# Try to list available functions
eval {
    # Test if we can find scanner_version
    $ffi->attach( scanner_version => [] => 'string' );
    print "✅ scanner_version attached\n";
    
    my $version = scanner_version();
    print "Version: $version\n";
} or do {
    print "❌ scanner_version failed: $@\n";
};

# Try scanner_init
eval {
    $ffi->attach( scanner_init => [] => 'int' );
    print "✅ scanner_init attached\n";
    
    my $result = scanner_init();
    print "Init result: $result\n";
} or do {
    print "❌ scanner_init failed: $@\n";
};

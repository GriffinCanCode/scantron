#!/usr/bin/env perl
use strict;
use warnings;
use lib 'lib';

# Test direct loading of ZigEngine
print "Testing ZigEngine loading and functionality...\n";

eval {
    require Scantron::Scanner::ZigEngine;
    print "✅ ZigEngine module loaded successfully!\n";
    
    my $engine = Scantron::Scanner::ZigEngine->new();
    print "✅ ZigEngine instance created successfully!\n";
    
    my $version = $engine->version();
    print "Scanner version: $version\n";
    
    print "✅ All basic tests passed!\n";
} or do {
    print "❌ Error: $@\n";
    
    # Debug library locations
    print "\nDebugging library locations...\n";
    my @paths = (
        'lib/Scantron/Scanner/zig/zig-out/lib/libscantron_scanner.dylib',
        'lib/Scantron/Scanner/zig/zig-out/lib/libscantron_scanner.so',
    );
    
    for my $path (@paths) {
        my $exists = -f $path ? "EXISTS" : "NOT FOUND";
        print "Path: $path -> $exists\n";
    }
};

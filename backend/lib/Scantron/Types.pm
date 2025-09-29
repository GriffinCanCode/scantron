package Scantron::Types;
use Type::Library -base;
use Type::Utils -all;
use Types::Standard qw(:all);

# Basic types
declare "ScanId", as Str, where { $_ =~ /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/ };
declare "ProfileId", as Str, where { $_ =~ /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/ };
declare "JobId", as Int, where { $_ > 0 };
declare "Timestamp", as Int, where { $_ > 0 };

# Scan status enum
declare "ScanStatus", as Enum[qw(pending running completed failed stopped)];

# Use simpler inline type definitions for complex structures
# We'll validate these in the application code rather than at the type level

1;
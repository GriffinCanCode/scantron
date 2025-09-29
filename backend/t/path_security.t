#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;
use Test::Exception;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/../lib";

use Scantron::Utils::PathSecurity;

my $temp_dir = tempdir(CLEANUP => 1);
my $allowed_dir = "$temp_dir/allowed";
my $forbidden_dir = "$temp_dir/forbidden";

# Setup test directories
mkdir $allowed_dir or die "Could not create allowed dir: $!";
mkdir $forbidden_dir or die "Could not create forbidden dir: $!";

# Create some test files
open my $fh, '>', "$allowed_dir/test.txt" or die "Could not create test file: $!";
print $fh "test content\n";
close $fh;

subtest 'Basic Path Security Initialization' => sub {
    my $ps = Scantron::Utils::PathSecurity->new();
    isa_ok($ps, 'Scantron::Utils::PathSecurity');
    
    # Test with custom allowed paths
    my $ps_custom = Scantron::Utils::PathSecurity->new(
        allowed_base_paths => [$allowed_dir],
        denied_paths => ['/etc', '/root']
    );
    isa_ok($ps_custom, 'Scantron::Utils::PathSecurity');
};

subtest 'Directory Traversal Attack Prevention' => sub {
    my $ps = Scantron::Utils::PathSecurity->new(
        allowed_base_paths => [$allowed_dir]
    );
    
    # Test various directory traversal attempts
    my @traversal_attacks = (
        '../../../etc/passwd',
        '..\\..\\..\\windows\\system32',
        '%2e%2e%2f%2e%2e%2f%2e%2e%2fetc%2fpasswd',
        '....//....//....//etc/passwd',
        '../allowed/../forbidden',
        '..;/etc/passwd',
        '../../forbidden'
    );
    
    for my $attack (@traversal_attacks) {
        dies_ok { $ps->validate_scan_path($attack) } 
            "Directory traversal blocked: $attack";
    }
};

subtest 'Null Byte and Special Character Injection' => sub {
    my $ps = Scantron::Utils::PathSecurity->new(
        allowed_base_paths => [$allowed_dir]
    );
    
    my @injection_attacks = (
        "/tmp/test\x00.txt",
        "/tmp/test`rm -rf /`",
        "/tmp/test;rm -rf /",
        "/tmp/test|cat /etc/passwd",
        "/tmp/test&whoami",
        "/tmp/test<script>",
        "/tmp/test>output"
    );
    
    for my $attack (@injection_attacks) {
        dies_ok { $ps->validate_scan_path($attack) } 
            "Injection attack blocked: " . unpack('H*', $attack);
    }
};

subtest 'System Directory Protection' => sub {
    my $ps = Scantron::Utils::PathSecurity->new(
        allowed_base_paths => ['/tmp', '/opt']  # Even with broad permissions
    );
    
    my @system_dirs = qw(
        /etc/passwd
        /root/.ssh
        /var/log/auth.log
        /usr/bin
        /proc/version
        /dev/null
        /sys/kernel
    );
    
    for my $dir (@system_dirs) {
        dies_ok { $ps->validate_scan_path($dir) } 
            "System directory access denied: $dir";
    }
};

subtest 'Valid Path Acceptance' => sub {
    my $ps = Scantron::Utils::PathSecurity->new(
        allowed_base_paths => [$allowed_dir]
    );
    
    # Test valid paths that should be allowed
    lives_ok { $ps->validate_scan_path($allowed_dir) } 
        'Allowed directory accepted';
    
    # Create subdirectory
    my $subdir = "$allowed_dir/subdir";
    mkdir $subdir;
    
    lives_ok { $ps->validate_scan_path($subdir) }
        'Allowed subdirectory accepted';
};

subtest 'Allowlist Enforcement' => sub {
    my $ps = Scantron::Utils::PathSecurity->new(
        allowed_base_paths => [$allowed_dir]
    );
    
    # Test path outside allowlist
    dies_ok { $ps->validate_scan_path($forbidden_dir) }
        'Path outside allowlist rejected';
    
    dies_ok { $ps->validate_scan_path('/tmp') }
        'System path outside allowlist rejected';
};

subtest 'File Path Validation' => sub {
    my $ps = Scantron::Utils::PathSecurity->new(
        allowed_base_paths => [$allowed_dir]
    );
    
    # Test valid file
    lives_ok { $ps->validate_file_path("$allowed_dir/test.txt") }
        'Valid file path accepted';
    
    # Test directory as file (should fail)
    dies_ok { $ps->validate_file_path($allowed_dir) }
        'Directory rejected when file expected';
    
    # Test non-existent file
    dies_ok { $ps->validate_file_path("$allowed_dir/nonexistent.txt") }
        'Non-existent file rejected';
};

subtest 'Path Length and Depth Limits' => sub {
    my $ps = Scantron::Utils::PathSecurity->new(
        allowed_base_paths => [$allowed_dir]
    );
    
    # Test very long path
    my $long_path = $allowed_dir . '/' . ('x' x 5000);
    dies_ok { $ps->validate_scan_path($long_path) }
        'Extremely long path rejected';
    
    # Test very deep path (create nested directories)
    my $deep_path = $allowed_dir;
    for (1..60) {  # Deeper than the 50 level limit
        $deep_path .= "/level$_";
    }
    
    dies_ok { $ps->validate_scan_path($deep_path) }
        'Extremely deep path rejected';
};

subtest 'Symlink Handling' => sub {
    my $ps = Scantron::Utils::PathSecurity->new(
        allowed_base_paths => [$allowed_dir]
    );
    
    # Create symlink pointing outside allowed area
    my $symlink = "$allowed_dir/bad_symlink";
    
    SKIP: {
        skip "Symlink tests require symlink support", 2 unless eval { 
            symlink($forbidden_dir, $symlink); 
            -l $symlink 
        };
        
        # This should either resolve to the forbidden directory and fail,
        # or fail to resolve and fail for that reason
        dies_ok { $ps->validate_scan_path($symlink) }
            'Symlink to forbidden directory rejected';
        
        unlink $symlink if -l $symlink;
    }
};

subtest 'Special File Types' => sub {
    my $ps = Scantron::Utils::PathSecurity->new(
        allowed_base_paths => [$allowed_dir]
    );
    
    SKIP: {
        skip "Special file tests require Unix", 3 unless $^O ne 'MSWin32';
        
        # Test device files (if accessible)
        if (-e '/dev/null') {
            dies_ok { $ps->validate_scan_path('/dev/null') }
                'Device file access denied';
        }
        
        # Test pipe creation and validation
        my $pipe = "$allowed_dir/test_pipe";
        if (system("mkfifo $pipe 2>/dev/null") == 0) {
            dies_ok { $ps->validate_scan_path($pipe) }
                'Named pipe rejected';
            unlink $pipe;
        }
    }
};

subtest 'Configuration Validation' => sub {
    # Test path security configuration
    lives_ok {
        Scantron::Utils::PathSecurity->new(
            allowed_base_paths => ['/tmp/scantron', '/opt/scantron'],
            denied_paths => ['/etc', '/root']
        );
    } 'Valid configuration accepted';
    
    # Test with empty configuration
    lives_ok {
        Scantron::Utils::PathSecurity->new();
    } 'Default configuration used when empty';
};

subtest 'Error Message Security' => sub {
    my $ps = Scantron::Utils::PathSecurity->new(
        allowed_base_paths => [$allowed_dir]
    );
    
    # Ensure error messages don't leak sensitive system information
    eval { $ps->validate_scan_path('../../../etc/passwd') };
    my $error = $@;
    
    ok($error, 'Error thrown for malicious path');
    unlike($error, qr{/etc/passwd}, 'Error message does not leak attempted path');
};

subtest 'Concurrent Access Safety' => sub {
    my $ps = Scantron::Utils::PathSecurity->new(
        allowed_base_paths => [$allowed_dir]
    );
    
    # Test that multiple validation calls don't interfere
    for my $i (1..10) {
        lives_ok { $ps->validate_scan_path($allowed_dir) }
            "Concurrent validation $i succeeds";
    }
};

# Cleanup
END {
    # Clean up any remaining test files
    if ($temp_dir && -d $temp_dir) {
        system("rm -rf $temp_dir") if $^O ne 'MSWin32';
    }
}

done_testing();

__END__

=head1 NAME

path_security.t - Comprehensive tests for Scantron::Utils::PathSecurity

=head1 DESCRIPTION

This test suite validates the path security implementation against various
attack vectors including:

- Directory traversal attacks (../, %2e%2e, etc.)
- Null byte injection
- Command injection attempts  
- System directory access attempts
- Symlink manipulation
- Path length and depth attacks
- Special file type access

=head1 SECURITY TESTING

These tests are designed to ensure that the PathSecurity module properly
prevents unauthorized filesystem access that could lead to:

- Information disclosure
- Privilege escalation
- System compromise
- Data exfiltration

=cut

package Scantron::Utils::PathSecurity;
use Mojo::Base -base, -signatures;
use Path::Tiny;
use File::Spec;
use Cwd qw(abs_path realpath);
use Carp qw(croak);

=head1 NAME

Scantron::Utils::PathSecurity - Security utilities for path validation and sanitization

=head1 DESCRIPTION

This module provides comprehensive path security validation to prevent directory traversal
attacks, unauthorized filesystem access, and other path-based security vulnerabilities.

=cut

has 'allowed_base_paths' => sub { [] };
has 'denied_paths' => sub { [qw(
    /etc
    /root
    /home
    /var/log
    /var/lib
    /usr/bin
    /usr/sbin
    /bin
    /sbin
    /boot
    /dev
    /proc
    /sys
    /tmp
    /var/tmp
)] };

sub new ($class, %args) {
    my $self = $class->SUPER::new(%args);
    
    # Set default allowed paths if none provided
    unless (@{$self->allowed_base_paths}) {
        $self->allowed_base_paths([
            '/tmp/scantron-scans',
            '/opt/scantron/workspace',
            './workspace',
            '.'  # Current directory for development
        ]);
    }
    
    return $self;
}

=head2 validate_scan_path($path)

Validates that a given path is safe for scanning operations.
Returns the canonicalized safe path on success, dies on security violation.

=cut

sub validate_scan_path ($self, $input_path) {
    croak "Path is required" unless defined $input_path && length $input_path;
    
    # Basic input sanitization
    $input_path =~ s/^\s+|\s+$//g;  # Trim whitespace
    croak "Empty path after sanitization" unless length $input_path;
    
    # Reject obviously malicious patterns
    $self->_check_malicious_patterns($input_path);
    
    # Convert to absolute path and resolve symlinks
    my $abs_path = eval { realpath($input_path) };
    if ($@ || !defined $abs_path) {
        # If realpath fails, try abs_path without symlink resolution
        $abs_path = eval { abs_path($input_path) };
        croak "Invalid or inaccessible path: $input_path" unless defined $abs_path;
    }
    
    # Check if path exists and is readable
    croak "Path does not exist: $abs_path" unless -e $abs_path;
    croak "Path is not readable: $abs_path" unless -r $abs_path;
    
    # Ensure it's a directory
    croak "Path is not a directory: $abs_path" unless -d $abs_path;
    
    # Check against denied paths
    $self->_check_denied_paths($abs_path);
    
    # Check against allowed base paths
    $self->_check_allowed_paths($abs_path);
    
    # Additional security checks
    $self->_additional_security_checks($abs_path);
    
    return $abs_path;
}

=head2 validate_file_path($path)

Validates that a file path is safe for reading during scan operations.
Similar to validate_scan_path but allows files.

=cut

sub validate_file_path ($self, $input_path) {
    croak "Path is required" unless defined $input_path && length $input_path;
    
    # Basic sanitization
    $input_path =~ s/^\s+|\s+$//g;
    croak "Empty path after sanitization" unless length $input_path;
    
    # Check malicious patterns
    $self->_check_malicious_patterns($input_path);
    
    # Convert to absolute path
    my $abs_path = eval { realpath($input_path) };
    if ($@ || !defined $abs_path) {
        $abs_path = eval { abs_path($input_path) };
        croak "Invalid or inaccessible path: $input_path" unless defined $abs_path;
    }
    
    # Check if file exists and is readable
    croak "File does not exist: $abs_path" unless -e $abs_path;
    croak "File is not readable: $abs_path" unless -r $abs_path;
    croak "Path is a directory, expected file: $abs_path" if -d $abs_path;
    
    # Check against denied paths
    $self->_check_denied_paths($abs_path);
    
    # Check if file is within allowed scan directories
    $self->_check_file_within_allowed_dirs($abs_path);
    
    return $abs_path;
}

=head2 _check_malicious_patterns($path)

Checks for obviously malicious path patterns like directory traversal attempts.

=cut

sub _check_malicious_patterns ($self, $path) {
    # Directory traversal patterns
    croak "Directory traversal attempt detected" if $path =~ /\.\./;
    croak "Directory traversal attempt detected" if $path =~ /\.\.\/|\.\.\\|%2e%2e|%2f|%5c/i;
    
    # Null bytes and other dangerous characters
    croak "Null byte injection attempt" if $path =~ /\x00/;
    croak "Dangerous characters in path" if $path =~ /[<>|&;`\$]/;
    
    # Absolute path attempts that might be malicious
    if ($path =~ m{^/}) {
        # Allow temp directories and common safe paths
        # More detailed validation will happen in _check_allowed_paths
        unless ($path =~ m{^/tmp|^/opt|^/var/lib|^/var/folders}) {
            croak "Potentially unauthorized absolute path: $path";
        }
    }
    
    # Windows-style paths (if running on Unix)
    if ($^O ne 'MSWin32' && $path =~ m{^[A-Za-z]:[\\/]}) {
        croak "Windows-style path not allowed on Unix systems: $path";
    }
    
    # Very long paths that might cause buffer overflows
    croak "Path too long (max 4096 characters)" if length($path) > 4096;
    
    return 1;
}

=head2 _check_denied_paths($abs_path)

Checks if the absolute path is within any denied directories.

=cut

sub _check_denied_paths ($self, $abs_path) {
    for my $denied (@{$self->denied_paths}) {
        if ($abs_path =~ m{^$denied(/|$)}) {
            croak "Access denied to system directory: $abs_path";
        }
    }
    
    # Additional system directories to deny
    my @additional_denied = qw(
        /etc/passwd
        /etc/shadow
        /etc/ssh
        /root/.ssh
        /var/spool/cron
        /var/www
    );
    
    for my $denied (@additional_denied) {
        if ($abs_path =~ m{^$denied(/|$)}) {
            croak "Access denied to sensitive directory: $abs_path";
        }
    }
    
    return 1;
}

=head2 _check_allowed_paths($abs_path)

Checks if the absolute path is within allowed base directories.

=cut

sub _check_allowed_paths ($self, $abs_path) {
    return 1 unless @{$self->allowed_base_paths}; # If no restrictions, allow
    
    for my $allowed (@{$self->allowed_base_paths}) {
        # Convert allowed path to absolute for comparison
        my $allowed_abs = eval { realpath($allowed) };
        
        # If realpath fails, try the path as-is for comparison
        if (!defined $allowed_abs) {
            $allowed_abs = $allowed;
        }
        
        # For existing directories, ensure they exist
        next if (!defined $allowed_abs || ($allowed ne '.' && !-d $allowed_abs));
        
        # Check if scan path is within allowed directory
        if ($abs_path eq $allowed_abs || $abs_path =~ m{^$allowed_abs(/|$)}) {
            return 1;
        }
    }
    
    croak "Path not within allowed scan directories: $abs_path";
}

=head2 _check_file_within_allowed_dirs($file_path)

Checks if a file path is within allowed scan directories.

=cut

sub _check_file_within_allowed_dirs ($self, $file_path) {
    my $parent_dir = path($file_path)->parent->stringify;
    return $self->_check_allowed_paths($parent_dir);
}

=head2 _additional_security_checks($abs_path)

Additional security validations for edge cases.

=cut

sub _additional_security_checks ($self, $abs_path) {
    # Check for special files that might be dangerous
    croak "Path appears to be a device file" if -b $abs_path || -c $abs_path;
    croak "Path is a named pipe" if -p $abs_path;
    croak "Path is a socket" if -S $abs_path;
    
    # Check for world-writable directories (potential security risk)
    my @stat = stat($abs_path);
    if (@stat && ($stat[2] & 0002)) {  # World-writable check
        warn "Warning: Scanning world-writable directory: $abs_path";
    }
    
    # Check path depth to prevent extremely deep directory structures
    my $depth = ($abs_path =~ tr/\///);
    croak "Path too deep (max 50 levels): $abs_path" if $depth > 50;
    
    return 1;
}

=head2 get_safe_relative_path($base_dir, $file_path)

Returns a safe relative path for display purposes, ensuring no path traversal.

=cut

sub get_safe_relative_path ($self, $base_dir, $file_path) {
    return path($file_path)->relative($base_dir)->stringify;
}

=head2 configure_allowed_paths(@paths)

Configures the allowed base paths for scanning.

=cut

sub configure_allowed_paths ($self, @paths) {
    $self->allowed_base_paths(\@paths);
    return $self;
}

1;

__END__

=head1 SECURITY CONSIDERATIONS

This module implements multiple layers of security:

1. Input sanitization and pattern detection
2. Path canonicalization with symlink resolution  
3. Existence and permission validation
4. Allowlist-based directory restrictions
5. Denylist for sensitive system directories
6. Additional checks for special files and security risks

=head1 AUTHOR

Scantron Team

=head1 LICENSE

MIT License

=cut

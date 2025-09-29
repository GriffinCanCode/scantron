package Scantron::Utils::TransactionalStore;
use Mojo::Base 'Scantron::Utils::Store', -signatures;
use Path::Tiny;
use JSON::MaybeXS qw(encode_json decode_json);
use File::Copy qw(move);
use Fcntl qw(:flock);
use Time::HiRes qw(time);
use Carp qw(croak);

has 'backup_dir' => sub ($self) { $self->data_dir->child('backups') };
has 'temp_dir' => sub ($self) { $self->data_dir->child('temp') };

sub new ($class, @args) {
    my $self = $class->SUPER::new(@args);
    
    # Ensure backup and temp directories exist
    $self->backup_dir->mkpath;
    $self->temp_dir->mkpath;
    
    return $self;
}

# Transactional operations
sub transaction ($self, $code) {
    my @rollback_actions = ();
    my $success = 0;
    
    eval {
        my $rollback = sub (@actions) {
            push @rollback_actions, @actions;
        };
        
        $code->($rollback);
        $success = 1;
    };
    
    if ($@ || !$success) {
        # Execute rollback actions in reverse order
        for my $action (reverse @rollback_actions) {
            eval { $action->() };
            warn "Rollback action failed: $@" if $@;
        }
        
        croak "Transaction failed: $@" if $@;
        croak "Transaction failed: unknown error" unless $success;
    }
    
    return 1;
}

# Override save methods with atomic writes
sub save_scan ($self, $scan) {
    $self->_atomic_save('scans', "$scan->{id}.json", $scan);
}

sub save_profile ($self, $profile) {
    $self->_atomic_save('profiles', "$profile->{id}.json", $profile);
}

sub save_result ($self, $scan_id, $result) {
    $self->_atomic_save('results', "$scan_id.json", $result);
}

# Atomic file operations
sub _atomic_save ($self, $subdir, $filename, $data) {
    my $final_file = $self->data_dir->child($subdir, $filename);
    my $temp_file = $self->temp_dir->child("${filename}.tmp.$$");
    my $backup_file = $self->backup_dir->child($subdir, "${filename}.bak");
    
    eval {
        # Ensure subdirectories exist
        $backup_file->parent->mkpath;
        
        # Create backup if original exists
        if ($final_file->exists) {
            $final_file->copy($backup_file);
        }
        
        # Write to temporary file
        $temp_file->spew_utf8(encode_json($data));
        
        # Verify the written data
        my $written_data = decode_json($temp_file->slurp_utf8);
        $self->_verify_data_integrity($data, $written_data);
        
        # Atomic move to final location
        move($temp_file->stringify, $final_file->stringify)
            or croak "Failed to move temp file: $!";
        
        # Clean up temp file if it still exists
        $temp_file->remove if $temp_file->exists;
        
        return 1;
    };
    
    if ($@) {
        # Clean up temp file
        $temp_file->remove if $temp_file->exists;
        
        # Try to restore from backup
        if ($backup_file->exists) {
            $backup_file->copy($final_file);
        }
        
        croak "Atomic save failed: $@";
    }
}

# Safe delete with backup
sub delete_scan ($self, $scan_id) {
    my $scan_file = $self->data_dir->child('scans', "$scan_id.json");
    my $result_file = $self->data_dir->child('results', "$scan_id.json");
    
    return 0 unless $scan_file->exists;
    
    $self->transaction(sub ($rollback) {
        # Backup files before deletion
        my $timestamp = int(time * 1000);
        
        if ($scan_file->exists) {
            my $backup = $self->backup_dir->child('deleted', 'scans', "${scan_id}-${timestamp}.json");
            $backup->parent->mkpath;
            $scan_file->copy($backup);
            $rollback->(sub { $backup->copy($scan_file) });
            $scan_file->remove;
        }
        
        if ($result_file->exists) {
            my $backup = $self->backup_dir->child('deleted', 'results', "${scan_id}-${timestamp}.json");
            $backup->parent->mkpath;
            $result_file->copy($backup);
            $rollback->(sub { $backup->copy($result_file) });
            $result_file->remove;
        }
    });
    
    return 1;
}

sub delete_profile ($self, $profile_id) {
    my $file = $self->data_dir->child('profiles', "$profile_id.json");
    return 0 unless $file->exists;
    
    $self->transaction(sub ($rollback) {
        # Backup before deletion
        my $timestamp = int(time * 1000);
        my $backup = $self->backup_dir->child('deleted', 'profiles', "${profile_id}-${timestamp}.json");
        $backup->parent->mkpath;
        $file->copy($backup);
        $rollback->(sub { $backup->copy($file) });
        
        $file->remove;
    });
    
    return 1;
}

# File locking for concurrent access
sub _with_file_lock ($self, $file_path, $code) {
    my $lock_file = path($file_path . '.lock');
    
    open my $fh, '>', $lock_file or croak "Cannot create lock file: $!";
    
    if (flock($fh, LOCK_EX)) {
        eval { $code->() };
        my $error = $@;
        
        flock($fh, LOCK_UN);
        close $fh;
        $lock_file->remove if $lock_file->exists;
        
        croak $error if $error;
    } else {
        close $fh;
        croak "Cannot acquire file lock: $!";
    }
}

# Data integrity verification
sub _verify_data_integrity ($self, $original, $written) {
    # Basic structure verification
    if (ref $original ne ref $written) {
        croak "Data integrity check failed: type mismatch";
    }
    
    if (ref $original eq 'HASH') {
        # Check required fields exist
        for my $key (keys %$original) {
            unless (exists $written->{$key}) {
                croak "Data integrity check failed: missing key '$key'";
            }
        }
        
        # Verify critical fields match
        if ($original->{id} && $original->{id} ne $written->{id}) {
            croak "Data integrity check failed: ID mismatch";
        }
    }
}

# Recovery operations
sub list_backups ($self, $type = undef) {
    my $backup_root = $self->backup_dir;
    my @backups;
    
    my @search_dirs = $type ? ($type) : qw(scans profiles results);
    
    for my $dir (@search_dirs) {
        my $dir_path = $backup_root->child($dir);
        next unless $dir_path->exists;
        
        for my $file ($dir_path->children(qr/\.json$/)) {
            my $stat = $file->stat;
            push @backups, {
                type => $dir,
                file => $file->basename,
                path => $file->stringify,
                size => $stat->size,
                mtime => $stat->mtime
            };
        }
    }
    
    return [sort { $b->{mtime} <=> $a->{mtime} } @backups];
}

sub restore_from_backup ($self, $backup_path) {
    my $backup_file = path($backup_path);
    croak "Backup file does not exist: $backup_path" unless $backup_file->exists;
    
    # Parse backup path to determine target
    my $relative_path = $backup_file->relative($self->backup_dir);
    my @parts = $relative_path->parts;
    
    croak "Invalid backup path structure" unless @parts >= 2;
    
    my $type = $parts[0];
    my $filename = $parts[-1];
    
    # Remove timestamp suffix if present
    $filename =~ s/-\d+\.json$/.json/;
    
    my $target_file = $self->data_dir->child($type, $filename);
    
    $self->transaction(sub ($rollback) {
        # Backup current file if it exists
        if ($target_file->exists) {
            my $current_backup = $self->temp_dir->child("restore_backup_$$");
            $target_file->copy($current_backup);
            $rollback->(sub { $current_backup->copy($target_file) });
        }
        
        # Restore from backup
        $backup_file->copy($target_file);
    });
    
    return 1;
}

# Cleanup operations
sub cleanup_old_backups ($self, $days = 30) {
    my $cutoff_time = time - ($days * 24 * 60 * 60);
    my $removed = 0;
    
    for my $backup (@{$self->list_backups}) {
        if ($backup->{mtime} < $cutoff_time) {
            path($backup->{path})->remove;
            $removed++;
        }
    }
    
    return $removed;
}

sub get_storage_stats ($self) {
    my %stats = (
        scans => 0,
        profiles => 0,
        results => 0,
        backups => 0,
        temp_files => 0,
        total_size => 0
    );
    
    # Count data files
    for my $type (qw(scans profiles results)) {
        my $dir = $self->data_dir->child($type);
        if ($dir->exists) {
            my @files = $dir->children(qr/\.json$/);
            $stats{$type} = scalar @files;
            $stats{total_size} += $_->stat->size for @files;
        }
    }
    
    # Count backups
    my $backup_count = @{$self->list_backups};
    $stats{backups} = $backup_count;
    
    # Count temp files
    if ($self->temp_dir->exists) {
        my @temp_files = $self->temp_dir->children;
        $stats{temp_files} = scalar @temp_files;
    }
    
    return \%stats;
}

1;

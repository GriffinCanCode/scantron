package Scantron::Service::ScanService;
use Mojo::Base -base, -signatures;
use Scantron::Types qw(:all);
use Scantron::Utils::TransactionalStore;
use Scantron::Utils::PathSecurity;
use Scantron::Scanner::Engine;
use Scantron::Service::ProfileService;
use Scantron::Service::JobService;
use UUID::Tiny ':std';
use Time::HiRes qw(time);
use Carp qw(croak);

has 'store' => sub { Scantron::Utils::TransactionalStore->new };
has 'profile_service' => sub { Scantron::Service::ProfileService->new };
has 'path_security' => sub { Scantron::Utils::PathSecurity->new };
has 'job_service' => sub { Scantron::Service::JobService->new };

sub list_scans ($self) {
    return $self->store->list_scans;
}

sub get_scan ($self, $scan_id) {
    unless (ScanId->check($scan_id)) {
        croak "Invalid scan ID: $scan_id";
    }
    
    my $scan = $self->store->get_scan($scan_id);
    croak "Scan not found: $scan_id" unless $scan;
    
    return $scan;
}

sub create_scan ($self, $params) {
    # Validate required fields
    my @required = qw(profile_id target);
    for my $field (@required) {
        croak "Missing required field: $field" unless exists $params->{$field};
    }
    
    # Validate profile exists
    my $profile = eval { $self->profile_service->get_profile($params->{profile_id}) };
    croak "Invalid or non-existent profile: $params->{profile_id}" if $@;
    
    # Validate and sanitize target path for security
    my $target = $params->{target};
    croak "Target must be a hash reference" unless ref $target eq 'HASH';
    croak "Target must have 'path' field" unless $target->{path};
    
    # Use PathSecurity module to validate the path
    my $validated_path = eval { 
        $self->path_security->validate_scan_path($target->{path}) 
    };
    croak "Path security validation failed: $@" if $@;
    
    # Update target with validated path
    $target->{path} = $validated_path;
    
    # Create scan configuration
    my $scan_id = create_uuid_as_string(UUID_V4);
    my $now = int(time * 1000);
    
    my $scan_config = {
        id => $scan_id,
        profile_id => $params->{profile_id},
        target => $target,
        parallel_jobs => $self->_validate_parallel_jobs($params->{parallel_jobs}),
        max_depth => $self->_validate_max_depth($params->{max_depth}),
        follow_symlinks => $params->{follow_symlinks} // 0,
        status => 'pending',
        created_at => $now
    };
    
    # Store scan configuration
    $self->store->save_scan($scan_config);
    
    return $scan_id;
}

sub start_scan ($self, $scan_id, $notification_callback = undef) {
    my $scan = $self->get_scan($scan_id);
    
    croak "Cannot start scan in status: $scan->{status}" 
        unless $scan->{status} eq 'pending';
    
    # Get scan profile
    my $profile = $self->profile_service->get_profile($scan->{profile_id});
    
    # Update status to running
    $scan->{status} = 'running';
    $scan->{started_at} = int(time * 1000);
    $self->store->save_scan($scan);
    
    # Start scan asynchronously
    $self->_start_scan_async($scan, $profile, $notification_callback);
    
    return $scan;
}

sub stop_scan ($self, $scan_id) {
    my $scan = $self->get_scan($scan_id);
    
    croak "Cannot stop scan in status: $scan->{status}" 
        unless $scan->{status} eq 'running';
    
    # Try to cancel the job if it exists
    if ($scan->{job_id}) {
        eval { $self->job_service->cancel_scan_job($scan_id) };
        # Don't fail if job cancellation fails - scan might already be done
    }
    
    # Update status to stopped
    $scan->{status} = 'stopped';
    $scan->{stopped_at} = int(time * 1000);
    $self->store->save_scan($scan);
    
    return $scan;
}

sub delete_scan ($self, $scan_id) {
    my $scan = $self->get_scan($scan_id); # Validates existence
    
    # Don't allow deletion of running scans
    croak "Cannot delete running scan" if $scan->{status} eq 'running';
    
    return $self->store->delete_scan($scan_id);
}

sub get_scan_results ($self, $scan_id) {
    my $scan = $self->get_scan($scan_id); # Validates existence
    return $self->store->get_result($scan_id);
}

sub _validate_parallel_jobs ($self, $jobs) {
    $jobs //= 4; # Default value
    croak "Parallel jobs must be a positive integer" unless $jobs =~ /^\d+$/ && $jobs > 0;
    croak "Parallel jobs cannot exceed 16" if $jobs > 16;
    return $jobs;
}

sub _validate_max_depth ($self, $depth) {
    $depth //= 100; # Default value
    croak "Max depth must be a positive integer" unless $depth =~ /^\d+$/ && $depth > 0;
    croak "Max depth cannot exceed 1000" if $depth > 1000;
    return $depth;
}

sub _start_scan_async ($self, $scan, $profile, $notification_callback) {
    # Enqueue scan job instead of forking
    eval {
        my $job_id = $self->job_service->enqueue_scan($scan, $profile);
        
        # Store job ID with the scan for tracking
        $scan->{job_id} = $job_id;
        $self->store->save_scan($scan);
        
        return $job_id;
    };
    
    if ($@) {
        # Handle enqueue error
        $scan->{status} = 'failed';
        $scan->{error} = "Failed to enqueue scan job: $@";
        $scan->{failed_at} = int(time * 1000);
        $self->store->save_scan($scan);
        
        $notification_callback->('failed', $scan->{id}, "$@") if $notification_callback;
        croak "Failed to enqueue scan job: $@";
    }
}

1;

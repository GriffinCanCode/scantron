package Scantron::API::Scan;
use Mojo::Base 'Mojolicious::Controller', -signatures;
use Scantron::Types qw(:all);
use Scantron::Scanner::Engine;
use Scantron::Utils::Store;
use Scantron::Utils::PathSecurity;
use UUID::Tiny ':std';
use Time::HiRes qw(time);

has 'store' => sub { Scantron::Utils::Store->new };
has 'path_security' => sub { 
    my $config = shift->app->config->{path_security} || {};
    return Scantron::Utils::PathSecurity->new(
        allowed_base_paths => $config->{allowed_base_paths} || [],
        denied_paths => $config->{denied_paths} || []
    );
};

sub list ($self) {
    my $scans = $self->store->list_scans;
    $self->render(json => { scans => $scans });
}

sub show ($self) {
    my $id = $self->param('id');
    
    unless (ScanId->check($id)) {
        return $self->render(json => { error => 'Invalid scan ID' }, status => 400);
    }
    
    my $scan = $self->store->get_scan($id);
    unless ($scan) {
        return $self->render(json => { error => 'Scan not found' }, status => 404);
    }
    
    $self->render(json => { scan => $scan });
}

sub create ($self) {
    my $params = $self->req->json;
    
    # Validate input
    my $validation = $self->validation;
    $validation->input($params);
    $validation->required('profile_id');
    $validation->required('target');
    
    if ($validation->has_error) {
        return $self->render(json => { 
            error => 'Validation failed',
            details => $validation->errors
        }, status => 400);
    }
    
    # Validate and sanitize target path for security
    my $target_path;
    eval {
        # Extract path from target (handle both string and hash formats)
        my $raw_path = ref $params->{target} eq 'HASH' 
            ? $params->{target}->{path} 
            : $params->{target};
        
        $target_path = $self->path_security->validate_scan_path($raw_path);
    };
    if ($@) {
        return $self->render(json => { 
            error => "Path security violation: $@"
        }, status => 403);
    }
    
    # Create scan configuration with validated path
    my $scan_id = create_uuid_as_string(UUID_V4);
    my $now = int(time * 1000);
    
    my $scan_config = {
        id => $scan_id,
        profile_id => $params->{profile_id},
        target => { path => $target_path },  # Always use hash format with validated path
        parallel_jobs => $params->{parallel_jobs} // 4,
        max_depth => $params->{max_depth} // 100,
        follow_symlinks => $params->{follow_symlinks} // 0,
        status => 'pending',
        created_at => $now
    };
    
    # Basic validation - scan config structure
    unless ($scan_config->{id} && $scan_config->{profile_id} && $scan_config->{target}) {
        return $self->render(json => { 
            error => 'Invalid scan configuration - missing required fields',
        }, status => 400);
    }
    
    # Store scan configuration
    $self->store->save_scan($scan_config);
    
    # Get the full scan object to return
    my $scan = $self->store->get_scan($scan_id);
    
    $self->render(json => { scan => $scan }, status => 201);
}

sub start ($self) {
    my $scan_id = $self->param('id');
    
    unless (ScanId->check($scan_id)) {
        return $self->render(json => { error => 'Invalid scan ID' }, status => 400);
    }
    
    my $scan = $self->store->get_scan($scan_id);
    unless ($scan) {
        return $self->render(json => { error => 'Scan not found' }, status => 404);
    }
    
    if ($scan->{status} ne 'pending') {
        return $self->render(json => { 
            error => "Cannot start scan in status: $scan->{status}"
        }, status => 400);
    }
    
    # Get scan profile
    my $profile = $self->store->get_profile($scan->{profile_id});
    unless ($profile) {
        return $self->render(json => { error => 'Scan profile not found' }, status => 404);
    }
    
    # Start scan asynchronously
    $self->_start_scan_async($scan, $profile);
    
    # Get updated scan object to return
    my $updated_scan = $self->store->get_scan($scan_id);
    
    $self->render(json => { scan => $updated_scan });
}

sub stop ($self) {
    my $scan_id = $self->param('id');
    
    unless (ScanId->check($scan_id)) {
        return $self->render(json => { error => 'Invalid scan ID' }, status => 400);
    }
    
    my $scan = $self->store->get_scan($scan_id);
    unless ($scan) {
        return $self->render(json => { error => 'Scan not found' }, status => 404);
    }
    
    if ($scan->{status} ne 'running') {
        return $self->render(json => { 
            error => "Cannot stop scan in status: $scan->{status}"
        }, status => 400);
    }
    
    # Update status to stopped
    $scan->{status} = 'stopped';
    $self->store->save_scan($scan);
    
    $self->render(json => { message => 'Scan stopped' });
}

sub delete ($self) {
    my $scan_id = $self->param('id');
    
    unless (ScanId->check($scan_id)) {
        return $self->render(json => { error => 'Invalid scan ID' }, status => 400);
    }
    
    my $deleted = $self->store->delete_scan($scan_id);
    unless ($deleted) {
        return $self->render(json => { error => 'Scan not found' }, status => 404);
    }
    
    $self->render(json => { message => 'Scan deleted successfully' });
}

sub _start_scan_async ($self, $scan, $profile) {
    # Update status to running
    $scan->{status} = 'running';
    $self->store->save_scan($scan);
    
    # Fork process for scanning
    my $pid = fork();
    if ($pid == 0) {
        # Child process - perform the scan
        eval {
            my $start_time = time;
            
            my $engine = Scantron::Scanner::Engine->new(
                profile => $profile,
                target => $scan->{target},
                max_workers => $scan->{parallel_jobs}
            );
            
            my $result = $engine->scan;
            $result->{stats}->{duration_ms} = int((time - $start_time) * 1000);
            
            # Save results
            $self->store->save_result($scan->{id}, $result);
            
            # Update scan status
            $scan->{status} = 'completed';
            $scan->{completed_at} = int(time * 1000);
            $self->store->save_scan($scan);
            
            # Notify via WebSocket
            $self->_notify_scan_complete($scan->{id});
        };
        
        if ($@) {
            # Handle error
            $scan->{status} = 'failed';
            $scan->{error} = "$@";
            $self->store->save_scan($scan);
            $self->_notify_scan_failed($scan->{id}, "$@");
        }
        
        exit 0;
    }
}

sub _notify_scan_complete ($self, $scan_id) {
    # Send WebSocket notification (implementation depends on WebSocket handler)
    $self->app->plugins->emit('scan.completed' => $scan_id);
}

sub _notify_scan_failed ($self, $scan_id, $error) {
    # Send WebSocket notification
    $self->app->plugins->emit('scan.failed' => $scan_id, $error);
}

1;

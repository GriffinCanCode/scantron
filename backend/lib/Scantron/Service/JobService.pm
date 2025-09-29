package Scantron::Service::JobService;
use Mojo::Base -base, -signatures;
use Scantron::Types qw(:all);
use Scantron::Config;
use JSON::MaybeXS;
use UUID::Tiny ':std';
use Time::HiRes qw(time);
use File::Path qw(make_path);
use File::Slurp qw(read_file write_file);
use Carp qw(croak);

has 'config' => sub { Scantron::Config->instance->load };
has 'jobs_dir' => sub {
    my $self = shift;
    my $config = $self->config;
    my $jobs_config = $config->{jobs} || {};
    my $dir = $jobs_config->{database} || 'data/jobs';
    make_path($dir) unless -d $dir;
    return $dir;
};

sub new ($class, %args) {
    my $self = $class->SUPER::new(%args);
    # Ensure jobs directory exists
    $self->jobs_dir;
    return $self;
}

sub enqueue_scan ($self, $scan, $profile, $options = {}) {
    croak "Scan data is required" unless $scan;
    croak "Profile data is required" unless $profile;
    
    my $job_id = int(time * 1000) . int(rand(10000));
    my $queue = $options->{queue} || 'default';
    my $priority = $options->{priority} || 0;
    my $delay = $options->{delay} || 0;
    
    my $job_data = {
        id => $job_id,
        task => 'scan',
        state => 'inactive',
        queue => $queue,
        priority => $priority,
        created => time,
        started => undef,
        finished => undef,
        args => [$scan, $profile],
        result => undef,
        retries => 0,
        notes => {
            scan_id => $scan->{id},
            profile_id => $profile->{id},
            created_by => 'ScanService'
        }
    };
    
    # Write job to file
    my $job_file = $self->jobs_dir . "/$job_id.json";
    write_file($job_file, encode_json($job_data));
    
    return $job_id;
}

sub get_job ($self, $job_id) {
    my $job_file = $self->jobs_dir . "/$job_id.json";
    return undef unless -f $job_file;
    
    my $job_data = decode_json(read_file($job_file));
    return bless { info => $job_data }, 'Scantron::Service::JobService::Job';
}

sub get_scan_job ($self, $scan_id) {
    my $jobs_dir = $self->jobs_dir;
    opendir(my $dh, $jobs_dir) or return undef;
    
    while (my $file = readdir($dh)) {
        next unless $file =~ /\.json$/;
        
        my $job_data = eval { decode_json(read_file("$jobs_dir/$file")) };
        next if $@;
        
        if ($job_data->{notes} && $job_data->{notes}->{scan_id} eq $scan_id) {
            closedir($dh);
            return bless { info => $job_data }, 'Scantron::Service::JobService::Job';
        }
    }
    
    closedir($dh);
    return undef;
}

sub cancel_scan_job ($self, $scan_id) {
    my $job = $self->get_scan_job($scan_id);
    return 0 unless $job;
    
    my $job_data = $job->info;
    
    # Update job state to cancelled if not already running
    if ($job_data->{state} eq 'inactive') {
        $job_data->{state} = 'cancelled';
        $job_data->{finished} = time;
        
        my $job_file = $self->jobs_dir . "/" . $job_data->{id} . ".json";
        write_file($job_file, encode_json($job_data));
        return 1;
    }
    
    return 0;
}

sub get_queue_stats ($self) {
    my $jobs_dir = $self->jobs_dir;
    opendir(my $dh, $jobs_dir) or return {
        active_jobs => 0,
        inactive_jobs => 0,
        failed_jobs => 0,
        finished_jobs => 0,
        active_workers => 0,
        inactive_workers => 0
    };
    
    my %stats = (
        active_jobs => 0,
        inactive_jobs => 0,
        failed_jobs => 0,
        finished_jobs => 0,
        active_workers => 0,
        inactive_workers => 0
    );
    
    while (my $file = readdir($dh)) {
        next unless $file =~ /\.json$/;
        
        my $job_data = eval { decode_json(read_file("$jobs_dir/$file")) };
        next if $@;
        
        my $state = $job_data->{state};
        $stats{active_jobs}++ if $state eq 'active';
        $stats{inactive_jobs}++ if $state eq 'inactive';
        $stats{failed_jobs}++ if $state eq 'failed';
        $stats{finished_jobs}++ if $state eq 'finished';
    }
    
    closedir($dh);
    return \%stats;
}

sub start_worker ($self, $options = {}) {
    my $config = $self->config;
    my $jobs_config = $config->{jobs} || {};
    
    my $worker_options = {
        heartbeat => $options->{heartbeat} || $jobs_config->{heartbeat} || 300,
        max_jobs => $options->{max_jobs} || $jobs_config->{max_jobs} || 50,
        queues => $options->{queues} || [$jobs_config->{queue} || 'default']
    };
    
    my $jobs_processed = 0;
    my $running = 1;
    
    # Set up signal handlers
    $SIG{INT} = $SIG{TERM} = sub { $running = 0; };
    
    print "Worker started (PID: $$)\n";
    print "Processing queues: " . join(', ', @{$worker_options->{queues}}) . "\n";
    
    while ($running && $jobs_processed < $worker_options->{max_jobs}) {
        my $job = $self->_get_next_job($worker_options->{queues});
        
        if ($job) {
            print "Processing job: " . $job->info->{id} . "\n";
            $self->_process_job($job);
            $jobs_processed++;
        } else {
            # No jobs available, sleep briefly
            sleep 1;
        }
    }
    
    print "Worker finished (processed $jobs_processed jobs)\n";
    return $jobs_processed;
}

sub _get_next_job ($self, $queues) {
    my $jobs_dir = $self->jobs_dir;
    opendir(my $dh, $jobs_dir) or return undef;
    
    my @inactive_jobs;
    while (my $file = readdir($dh)) {
        next unless $file =~ /\.json$/;
        
        my $job_data = eval { decode_json(read_file("$jobs_dir/$file")) };
        next if $@;
        
        if ($job_data->{state} eq 'inactive' && 
            grep { $_ eq $job_data->{queue} } @$queues) {
            push @inactive_jobs, $job_data;
        }
    }
    
    closedir($dh);
    
    # Sort by priority (higher first), then by creation time
    @inactive_jobs = sort { 
        $b->{priority} <=> $a->{priority} || 
        $a->{created} <=> $b->{created} 
    } @inactive_jobs;
    
    return undef unless @inactive_jobs;
    
    my $job_data = $inactive_jobs[0];
    return bless { info => $job_data }, 'Scantron::Service::JobService::Job';
}

sub _process_job ($self, $job) {
    my $job_data = $job->info;
    my $job_id = $job_data->{id};
    
    # Mark job as active
    $job_data->{state} = 'active';
    $job_data->{started} = time;
    
    my $job_file = $self->jobs_dir . "/$job_id.json";
    write_file($job_file, encode_json($job_data));
    
    eval {
        if ($job_data->{task} eq 'scan') {
            $self->_process_scan_job($job_data->{args}->[0], $job_data->{args}->[1]);
        } else {
            die "Unknown job task: " . $job_data->{task};
        }
        
        # Mark job as finished
        $job_data->{state} = 'finished';
        $job_data->{finished} = time;
        $job_data->{result} = { status => 'completed' };
    };
    
    if ($@) {
        # Mark job as failed
        $job_data->{state} = 'failed';
        $job_data->{finished} = time;
        $job_data->{result} = { error => "$@" };
    }
    
    # Update job file
    write_file($job_file, encode_json($job_data));
}

sub _process_scan_job ($self, $scan_data, $profile_data) {
    my $scan_id = $scan_data->{id};
    
    # Import required modules in the worker
    require Scantron::Scanner::Engine;
    require Scantron::Utils::TransactionalStore;
    
    my $store = Scantron::Utils::TransactionalStore->new;
    my $start_time = time;
    
    # Update scan status to running
    $scan_data->{status} = 'running';
    $scan_data->{started_at} = int(time * 1000);
    $store->save_scan($scan_data);
    
    # Create scanner engine
    my $engine = Scantron::Scanner::Engine->new(
        profile => $profile_data,
        target => $scan_data->{target},
        max_workers => $scan_data->{parallel_jobs}
    );
    
    # Perform the scan
    my $result = $engine->scan;
    $result->{stats}->{duration_ms} = int((time - $start_time) * 1000);
    
    # Save results
    $store->save_result($scan_id, $result);
    
    # Update scan status to completed
    $scan_data->{status} = 'completed';
    $scan_data->{completed_at} = int(time * 1000);
    $store->save_scan($scan_data);
}

# Simple job class to mimic Minion's API
package Scantron::Service::JobService::Job;
use Mojo::Base -base, -signatures;

has 'info';

sub note ($self, %notes) {
    # In a real implementation, this would update job notes
    # For now, we'll just store them in memory
    $self->info->{notes} ||= {};
    $self->info->{notes}->{$_} = $notes{$_} for keys %notes;
}

sub fail ($self, $reason) {
    $self->info->{state} = 'failed';
    $self->info->{finished} = time;
    $self->info->{result} = { error => $reason };
}

1;
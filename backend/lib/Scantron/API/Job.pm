package Scantron::API::Job;
use Mojo::Base 'Mojolicious::Controller', -signatures;
use Scantron::Types qw(:all);

sub stats ($self) {
    my $stats = eval { $self->job_service->get_queue_stats };
    
    if ($@) {
        return $self->render(json => { error => "Failed to get queue stats: $@" }, status => 500);
    }
    
    $self->render(json => $stats);
}

sub show ($self) {
    my $job_id = $self->param('id');
    
    unless (JobId->check($job_id)) {
        return $self->render(json => { error => 'Invalid job ID' }, status => 400);
    }
    
    my $job = eval { $self->job_service->get_job($job_id) };
    
    if ($@) {
        return $self->render(json => { error => "Failed to get job: $@" }, status => 500);
    }
    
    unless ($job) {
        return $self->render(json => { error => 'Job not found' }, status => 404);
    }
    
    my $info = $job->info;
    my $job_data = {
        id => $info->{id},
        state => $info->{state},
        task => $info->{task},
        queue => $info->{queue},
        priority => $info->{priority},
        created => $info->{created},
        started => $info->{started},
        finished => $info->{finished},
        retries => $info->{retries},
        result => $info->{result},
        notes => $info->{notes}
    };
    
    $self->render(json => $job_data);
}

1;

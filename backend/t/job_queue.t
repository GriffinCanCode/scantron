#!/usr/bin/env perl

use strict;
use warnings;
use Test::More;
use Test::Exception;
use FindBin;
use lib "$FindBin::Bin/../lib";

use Scantron::Service::JobService;
use Scantron::Service::ProfileService;
use File::Temp qw(tempdir);
use JSON::MaybeXS;

# Set up test environment
my $test_dir = tempdir(CLEANUP => 1);
local $ENV{SCANTRON_DATA_DIR} = $test_dir;

subtest 'Job Service Creation' => sub {
    my $job_service;
    lives_ok { $job_service = Scantron::Service::JobService->new } 'Job service can be created';
    isa_ok($job_service, 'Scantron::Service::JobService');
    ok($job_service->jobs_dir, 'Jobs directory configured');
    ok(-d $job_service->jobs_dir, 'Jobs directory exists');
};

subtest 'Job Enqueue' => sub {
    my $job_service = Scantron::Service::JobService->new;
    my $profile_service = Scantron::Service::ProfileService->new;
    
    # Create a test profile
    my $profile_data = {
        name => "Test Profile",
        description => "Test scanning profile",
        patterns => [{
            name => "test_pattern",
            regex => "test.*regex",
            flags => "gi"
        }],
        file_filter => {
            include => ["*.txt"],
            exclude => ["*.log"]
        }
    };
    
    my $profile_id = $profile_service->create_profile($profile_data);
    my $profile = $profile_service->get_profile($profile_id);
    
    # Create test scan data
    my $scan = {
        id => "test-scan-123",
        profile_id => $profile_id,
        target => { path => $test_dir },
        parallel_jobs => 1,
        status => 'pending',
        created_at => time * 1000
    };
    
    # Test job enqueuing
    my $job_id;
    lives_ok { 
        $job_id = $job_service->enqueue_scan($scan, $profile) 
    } 'Scan job can be enqueued';
    
    ok($job_id, 'Job ID returned');
    ok($job_id =~ /^\d+$/, 'Job ID is numeric');
    
    # Test job retrieval
    my $job = $job_service->get_job($job_id);
    ok($job, 'Job can be retrieved');
    
    is($job->info->{task}, 'scan', 'Job has correct task type');
    is($job->info->{state}, 'inactive', 'Job is in inactive state');
    ok($job->info->{notes}, 'Job has notes');
    is($job->info->{notes}->{scan_id}, $scan->{id}, 'Job notes contain scan ID');
};

subtest 'Queue Stats' => sub {
    my $job_service = Scantron::Service::JobService->new;
    
    my $stats;
    lives_ok { $stats = $job_service->get_queue_stats } 'Queue stats can be retrieved';
    
    ok(exists $stats->{active_jobs}, 'Stats contain active_jobs');
    ok(exists $stats->{inactive_jobs}, 'Stats contain inactive_jobs');
    ok(exists $stats->{failed_jobs}, 'Stats contain failed_jobs');
    ok(exists $stats->{finished_jobs}, 'Stats contain finished_jobs');
    ok(exists $stats->{active_workers}, 'Stats contain active_workers');
    ok(exists $stats->{inactive_workers}, 'Stats contain inactive_workers');
    
    ok($stats->{inactive_jobs} >= 1, 'At least one inactive job exists');
};

subtest 'Job Search by Scan ID' => sub {
    my $job_service = Scantron::Service::JobService->new;
    
    # Should find the job we created earlier
    my $job = $job_service->get_scan_job("test-scan-123");
    ok($job, 'Can find job by scan ID');
    
    if ($job) {
        is($job->info->{notes}->{scan_id}, "test-scan-123", 'Found correct job');
    }
    
    # Should not find non-existent job
    my $missing_job = $job_service->get_scan_job("non-existent-scan");
    ok(!$missing_job, 'Returns undef for non-existent scan');
};

done_testing();

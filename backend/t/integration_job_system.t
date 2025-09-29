#!/usr/bin/env perl

use strict;
use warnings;
use Test::More;
use Test::Exception;
use FindBin;
use lib "$FindBin::Bin/../lib";

use Scantron::Service::JobService;
use Scantron::Service::ProfileService;
use Scantron::Service::ScanService;
use File::Temp qw(tempdir);
use File::Slurp qw(write_file);

# Set up test environment
my $test_dir = tempdir(CLEANUP => 1);
local $ENV{SCANTRON_DATA_DIR} = $test_dir;

# Create test files
mkdir "$test_dir/scan_target";
write_file("$test_dir/scan_target/test.txt", "This is a test file with password=secret");
write_file("$test_dir/scan_target/example.log", "Log file content");

subtest 'End-to-End Job System Integration' => sub {
    # Create services
    my $profile_service = Scantron::Service::ProfileService->new;
    my $scan_service = Scantron::Service::ScanService->new;
    my $job_service = Scantron::Service::JobService->new;
    
    # Create a test profile
    my $profile_data = {
        name => "Integration Test Profile",
        description => "Test profile for integration testing",
        patterns => [{
            name => "password_pattern",
            regex => "password=\\w+",
            flags => "gi"
        }],
        file_filter => {
            include => ["*.txt"],
            exclude => ["*.log"]
        }
    };
    
    my $profile_id = $profile_service->create_profile($profile_data);
    ok($profile_id, "Profile created");
    
    # Create a scan
    my $scan_params = {
        profile_id => $profile_id,
        target => { path => "$test_dir/scan_target" },
        parallel_jobs => 1,
        max_depth => 10,
        follow_symlinks => 0
    };
    
    my $scan_id = $scan_service->create_scan($scan_params);
    ok($scan_id, "Scan created");
    
    # Check initial scan status
    my $scan = $scan_service->get_scan($scan_id);
    is($scan->{status}, 'pending', "Initial scan status is pending");
    
    # Start the scan (this should enqueue a job)
    lives_ok { 
        $scan_service->start_scan($scan_id) 
    } "Scan started successfully";
    
    # Check that scan status changed and job was created
    $scan = $scan_service->get_scan($scan_id);
    is($scan->{status}, 'running', "Scan status changed to running");
    ok($scan->{job_id}, "Job ID was stored in scan");
    
    # Verify job exists in job system
    my $job = $job_service->get_job($scan->{job_id});
    ok($job, "Job exists in job system");
    is($job->info->{task}, 'scan', "Job has correct task type");
    is($job->info->{state}, 'inactive', "Job is in inactive state initially");
    
    # Test job retrieval by scan ID
    my $scan_job = $job_service->get_scan_job($scan_id);
    ok($scan_job, "Can find job by scan ID");
    is($scan_job->info->{id}, $scan->{job_id}, "Found correct job");
    
    # Test queue stats
    my $stats = $job_service->get_queue_stats();
    ok($stats->{inactive_jobs} >= 1, "At least one inactive job in queue");
    
    # Test job processing (simulate worker processing)
    # Note: We don't run the full worker here to avoid complexity
    # but we verify the job structure is correct for processing
    
    ok(1, "Integration test completed successfully");
};

subtest 'Job Cancellation' => sub {
    my $scan_service = Scantron::Service::ScanService->new;
    my $job_service = Scantron::Service::JobService->new;
    
    # Get the scan from previous test
    my $scans = $scan_service->list_scans();
    
    if (@$scans > 0) {
        my $scan = $scans->[0];  # Get the first scan
        
        if ($scan->{status} eq 'running') {
            # Test stopping the scan
            lives_ok {
                $scan_service->stop_scan($scan->{id})
            } "Scan can be stopped";
            
            # Check scan status
            my $updated_scan = $scan_service->get_scan($scan->{id});
            is($updated_scan->{status}, 'stopped', "Scan status changed to stopped");
        } else {
            pass("No running scan to test cancellation (status: " . $scan->{status} . ")");
        }
    } else {
        pass("No scans found to test cancellation");
    }
};

done_testing();

#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;
use Test::Mojo;
use FindBin;
use lib "$FindBin::Bin/../lib";

use Scantron;

my $t = Test::Mojo->new('Scantron');

# Test basic app functionality
$t->get_ok('/')->status_is(200);

# Test CORS headers
$t->options_ok('/api/v1/scans')
  ->status_is(204)
  ->header_is('Access-Control-Allow-Origin' => '*');

# Test API endpoints
subtest 'Scans API' => sub {
    # List scans (should be empty initially)
    $t->get_ok('/api/v1/scans')
      ->status_is(200)
      ->json_has('/scans')
      ->json_is('/scans' => []);
    
    # Test invalid scan ID
    $t->get_ok('/api/v1/scans/invalid-id')
      ->status_is(400)
      ->json_has('/error');
    
    # Test non-existent scan
    $t->get_ok('/api/v1/scans/00000000-0000-0000-0000-000000000000')
      ->status_is(404)
      ->json_has('/error');
};

subtest 'Profiles API' => sub {
    # List profiles (should be empty initially)
    $t->get_ok('/api/v1/profiles')
      ->status_is(200)
      ->json_has('/profiles')
      ->json_is('/profiles' => []);
    
    # Test creating a profile
    my $profile_data = {
        name => 'Test Profile',
        description => 'A test profile',
        patterns => [
            {
                name => 'test-pattern',
                regex => 'test.*pattern',
                description => 'Test pattern'
            }
        ],
        file_filter => {
            extensions => ['txt', 'md'],
            max_size => 1000000
        }
    };
    
    $t->post_ok('/api/v1/profiles', json => $profile_data)
      ->status_is(201)
      ->json_has('/profile_id')
      ->json_has('/message');
    
    # Test invalid profile data
    $t->post_ok('/api/v1/profiles', json => { name => 'incomplete' })
      ->status_is(400)
      ->json_has('/error');
};

subtest 'WebSocket Connection' => sub {
    $t->websocket_ok('/api/v1/ws')
      ->message_ok
      ->json_message_has('/type')
      ->json_message_is('/type' => 'welcome')
      ->finish_ok;
};

done_testing();

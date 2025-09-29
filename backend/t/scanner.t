#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;
use Test::Deep;
use FindBin;
use lib "$FindBin::Bin/../lib";

use Scantron::Scanner::Engine;
use Scantron::Types qw(:all);
use Path::Tiny;
use Time::HiRes qw(time);

# Test data
my $test_profile = {
    id => 'test-profile-123',
    name => 'Test Profile',
    description => 'Test profile for scanner',
    patterns => [
        {
            name => 'hardcoded-password',
            regex => 'password\s*=\s*["\']([^"\']+)["\']',
            description => 'Find hardcoded passwords'
        },
        {
            name => 'api-key',
            regex => 'api[_-]?key\s*[=:]\s*["\']?([a-zA-Z0-9]{20,})',
            description => 'Find API keys'
        }
    ],
    extractors => [],
    file_filter => {
        extensions => ['pl', 'pm', 'py', 'js'],
        exclude_patterns => ['test', 'spec'],
        max_size => 1048576
    },
    created_at => int(time * 1000),
    updated_at => int(time * 1000)
};

my $test_target = {
    type => 'local',
    path => '/tmp/scantron_test',
    credentials => undef,
    options => undef
};

# Create test files
sub setup_test_files {
    my $test_dir = path('/tmp/scantron_test');
    $test_dir->mkpath;
    
    # Create test files with patterns to match
    $test_dir->child('config.pl')->spew_utf8(qq{
my \$db_password = \$ENV{'DB_PASSWORD'} || "test_password_placeholder";
my \$api_key = \$ENV{'API_KEY'} || "test_api_key_placeholder_1234567890";
my \$safe_config = "this is fine";
    });
    
    $test_dir->child('app.py')->spew_utf8(qq{
password = os.environ.get('PASSWORD', 'test_pass_placeholder')
API_KEY = os.environ.get('API_KEY', 'test_key_placeholder_1234567890')
normal_variable = "nothing suspicious"
    });
    
    $test_dir->child('README.txt')->spew_utf8(qq{
This is a readme file with no patterns.
Just some documentation text.
    });
    
    return $test_dir;
}

sub cleanup_test_files {
    my $test_dir = path('/tmp/scantron_test');
    $test_dir->remove_tree if $test_dir->exists;
}

# Tests
subtest 'Scanner Engine Creation' => sub {
    my $engine = Scantron::Scanner::Engine->new(
        profile => $test_profile,
        target => $test_target,
        max_workers => 1
    );
    
    isa_ok($engine, 'Scantron::Scanner::Engine');
    is($engine->max_workers, 1, 'Max workers set correctly');
};

subtest 'File Discovery' => sub {
    setup_test_files();
    
    my $engine = Scantron::Scanner::Engine->new(
        profile => $test_profile,
        target => $test_target,
        max_workers => 1
    );
    
    my $files = $engine->_discover_files;
    
    ok(scalar @$files >= 2, 'Found expected test files');
    
    my @filenames = map { path($_)->basename } @$files;
    ok((grep { $_ eq 'config.pl' } @filenames), 'Found .pl file');
    ok((grep { $_ eq 'app.py' } @filenames), 'Found .py file');
    ok(!(grep { $_ eq 'README.txt' } @filenames), 'Excluded .txt file');
    
    cleanup_test_files();
};

subtest 'Pattern Matching' => sub {
    setup_test_files();
    
    my $engine = Scantron::Scanner::Engine->new(
        profile => $test_profile,
        target => $test_target,
        max_workers => 1
    );
    
    my $result = $engine->scan;
    
    ok($result->{matches}, 'Got matches array');
    ok(scalar @{$result->{matches}} > 0, 'Found some matches');
    
    my @pattern_names = map { $_->{pattern_name} } @{$result->{matches}};
    ok((grep { $_ eq 'hardcoded-password' } @pattern_names), 'Found password pattern');
    ok((grep { $_ eq 'api-key' } @pattern_names), 'Found API key pattern');
    
    # Check match structure
    my $first_match = $result->{matches}[0];
    ok($first_match->{file}, 'Match has file');
    ok($first_match->{line}, 'Match has line number');
    ok($first_match->{pattern_name}, 'Match has pattern name');
    ok($first_match->{content}, 'Match has content');
    
    cleanup_test_files();
};

subtest 'Statistics' => sub {
    setup_test_files();
    
    my $engine = Scantron::Scanner::Engine->new(
        profile => $test_profile,
        target => $test_target,
        max_workers => 1
    );
    
    my $result = $engine->scan;
    
    ok($result->{stats}, 'Got statistics');
    ok($result->{stats}{files_scanned} >= 2, 'Scanned expected files');
    ok($result->{stats}{matches_found} > 0, 'Found matches');
    is($result->{stats}{files_scanned}, scalar @{$result->{matches}} ? 2 : 2, 'File count matches');
    
    cleanup_test_files();
};

done_testing();

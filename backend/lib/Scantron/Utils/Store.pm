package Scantron::Utils::Store;
use Mojo::Base -base, -signatures;
use Scantron::Types qw(:all);
use Path::Tiny;
use JSON::MaybeXS qw(encode_json decode_json);
use File::Spec;

has 'data_dir' => sub { path('data') };

sub new ($class, @args) {
    my $self = $class->SUPER::new(@args);
    
    # Ensure data directories exist
    $self->data_dir->child('scans')->mkpath;
    $self->data_dir->child('profiles')->mkpath;
    $self->data_dir->child('results')->mkpath;
    
    return $self;
}

# Scan operations
sub list_scans ($self) {
    my @scans;
    my $scan_dir = $self->data_dir->child('scans');
    
    for my $file ($scan_dir->children(qr/\.json$/)) {
        my $scan = decode_json($file->slurp_utf8);
        push @scans, $scan;
    }
    
    return [sort { $b->{created_at} <=> $a->{created_at} } @scans];
}

sub get_scan ($self, $scan_id) {
    my $file = $self->data_dir->child('scans', "$scan_id.json");
    return undef unless $file->exists;
    
    return decode_json($file->slurp_utf8);
}

sub save_scan ($self, $scan) {
    my $file = $self->data_dir->child('scans', "$scan->{id}.json");
    $file->spew_utf8(encode_json($scan));
    return 1;
}

sub delete_scan ($self, $scan_id) {
    my $scan_file = $self->data_dir->child('scans', "$scan_id.json");
    my $result_file = $self->data_dir->child('results', "$scan_id.json");
    
    my $deleted = 0;
    if ($scan_file->exists) {
        $scan_file->remove;
        $deleted = 1;
    }
    
    # Also remove results if they exist
    if ($result_file->exists) {
        $result_file->remove;
    }
    
    return $deleted;
}

# Profile operations
sub list_profiles ($self) {
    my @profiles;
    my $profile_dir = $self->data_dir->child('profiles');
    
    for my $file ($profile_dir->children(qr/\.json$/)) {
        my $profile = decode_json($file->slurp_utf8);
        push @profiles, $profile;
    }
    
    return [sort { $a->{name} cmp $b->{name} } @profiles];
}

sub get_profile ($self, $profile_id) {
    my $file = $self->data_dir->child('profiles', "$profile_id.json");
    return undef unless $file->exists;
    
    return decode_json($file->slurp_utf8);
}

sub save_profile ($self, $profile) {
    my $file = $self->data_dir->child('profiles', "$profile->{id}.json");
    $file->spew_utf8(encode_json($profile));
    return 1;
}

sub delete_profile ($self, $profile_id) {
    my $file = $self->data_dir->child('profiles', "$profile_id.json");
    return 0 unless $file->exists;
    
    $file->remove;
    return 1;
}

sub get_scans_by_profile ($self, $profile_id) {
    my @matching_scans;
    
    for my $scan (@{$self->list_scans}) {
        if ($scan->{profile_id} eq $profile_id) {
            push @matching_scans, $scan;
        }
    }
    
    return \@matching_scans;
}

# Result operations
sub save_result ($self, $scan_id, $result) {
    my $file = $self->data_dir->child('results', "$scan_id.json");
    $file->spew_utf8(encode_json($result));
    return 1;
}

sub get_result ($self, $scan_id) {
    my $file = $self->data_dir->child('results', "$scan_id.json");
    return undef unless $file->exists;
    
    return decode_json($file->slurp_utf8);
}

sub list_results_for_scan ($self, $scan_id) {
    return $self->get_result($scan_id);
}

1;

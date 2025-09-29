package Scantron::Service::ProfileService;
use Mojo::Base -base, -signatures;
use Scantron::Types qw(:all);
use Scantron::Utils::TransactionalStore;
use UUID::Tiny ':std';
use Time::HiRes qw(time);
use Carp qw(croak);

has 'store' => sub { Scantron::Utils::TransactionalStore->new };

sub list_profiles ($self) {
    return $self->store->list_profiles;
}

sub get_profile ($self, $profile_id) {
    unless (ProfileId->check($profile_id)) {
        croak "Invalid profile ID: $profile_id";
    }
    
    my $profile = $self->store->get_profile($profile_id);
    croak "Profile not found: $profile_id" unless $profile;
    
    return $profile;
}

sub create_profile ($self, $params) {
    # Validate required fields
    my @required = qw(name patterns file_filter);
    for my $field (@required) {
        croak "Missing required field: $field" unless exists $params->{$field};
    }
    
    # Validate patterns structure
    croak "Patterns must be an array reference" 
        unless ref $params->{patterns} eq 'ARRAY';
    
    croak "At least one pattern is required"
        unless @{$params->{patterns}};
    
    # Validate each pattern
    for my $i (0 .. $#{$params->{patterns}}) {
        my $pattern = $params->{patterns}->[$i];
        croak "Pattern $i must have 'name' field" unless $pattern->{name};
        croak "Pattern $i must have 'regex' field" unless $pattern->{regex};
        
        # Test regex compilation
        eval { qr/$pattern->{regex}/ };
        croak "Invalid regex in pattern $i: $@" if $@;
    }
    
    # Validate file filter structure
    my $filter = $params->{file_filter};
    croak "File filter must be a hash reference" unless ref $filter eq 'HASH';
    
    # Create profile with generated ID and timestamps
    my $profile_id = create_uuid_as_string(UUID_V4);
    my $now = int(time * 1000);
    
    my $profile = {
        id => $profile_id,
        name => $params->{name},
        description => $params->{description} // '',
        patterns => $params->{patterns},
        extractors => $params->{extractors} // [],
        file_filter => $params->{file_filter},
        created_at => $now,
        updated_at => $now
    };
    
    # Validate extractors if provided
    $self->_validate_extractors($profile->{extractors}) if @{$profile->{extractors}};
    
    # Store profile
    $self->store->save_profile($profile);
    
    return $profile_id;
}

sub update_profile ($self, $profile_id, $params) {
    my $profile = $self->get_profile($profile_id);
    
    # Update allowed fields
    my @updatable = qw(name description patterns extractors file_filter);
    for my $field (@updatable) {
        if (exists $params->{$field}) {
            $profile->{$field} = $params->{$field};
        }
    }
    
    # Validate updated profile
    if ($profile->{patterns}) {
        croak "Patterns must be an array reference" 
            unless ref $profile->{patterns} eq 'ARRAY';
        croak "At least one pattern is required"
            unless @{$profile->{patterns}};
    }
    
    $profile->{updated_at} = int(time * 1000);
    
    # Store updated profile
    $self->store->save_profile($profile);
    
    return $profile;
}

sub delete_profile ($self, $profile_id) {
    my $profile = $self->get_profile($profile_id); # Validates existence
    
    # Check if profile is being used by any scans
    my $scans = $self->store->get_scans_by_profile($profile_id);
    if (@$scans) {
        croak "Cannot delete profile: it is being used by " . @$scans . " scan(s)";
    }
    
    return $self->store->delete_profile($profile_id);
}

sub _validate_extractors ($self, $extractors) {
    croak "Extractors must be an array reference" unless ref $extractors eq 'ARRAY';
    
    for my $i (0 .. $#$extractors) {
        my $extractor = $extractors->[$i];
        croak "Extractor $i must have 'type' field" unless $extractor->{type};
        
        my $type = $extractor->{type};
        unless ($type =~ /^(yaml|json|env)$/) {
            croak "Extractor $i has invalid type: $type (must be yaml, json, or env)";
        }
        
        # Validate type-specific fields
        if ($type eq 'yaml' || $type eq 'json') {
            croak "Extractor $i of type '$type' must have 'path' field" 
                unless $extractor->{path};
        }
        elsif ($type eq 'env') {
            # 'key' is optional for env extractors
        }
    }
}

1;

package Scantron::API::Profile;
use Mojo::Base 'Mojolicious::Controller', -signatures;

sub list ($self) {
    eval {
        my $profiles = $self->profile_service->list_profiles;
        $self->render(json => { profiles => $profiles });
    } or do {
        $self->render(json => { error => 'Failed to list profiles' }, status => 500);
    };
}

sub show ($self) {
    my $id = $self->param('id');
    
    eval {
        my $profile = $self->profile_service->get_profile($id);
        $self->render(json => { profile => $profile });
    } or do {
        my $error = $@;
        if ($error =~ /Invalid profile ID/) {
            $self->render(json => { error => 'Invalid profile ID' }, status => 400);
        } elsif ($error =~ /Profile not found/) {
            $self->render(json => { error => 'Profile not found' }, status => 404);
        } else {
            $self->render(json => { error => 'Failed to get profile' }, status => 500);
        }
    };
}

sub create ($self) {
    my $params = $self->req->json;
    
    eval {
        my $profile_id = $self->profile_service->create_profile($params);
        my $profile = $self->profile_service->get_profile($profile_id);
        $self->render(json => { profile => $profile }, status => 201);
    } or do {
        my $error = $@;
        $self->render(json => { 
            error => "Profile creation failed: $error"
        }, status => 400);
    };
}

sub update ($self) {
    my $id = $self->param('id');
    my $params = $self->req->json;
    
    eval {
        my $profile = $self->profile_service->update_profile($id, $params);
        $self->render(json => { profile => $profile });
    } or do {
        my $error = $@;
        if ($error =~ /Invalid profile ID/) {
            $self->render(json => { error => 'Invalid profile ID' }, status => 400);
        } elsif ($error =~ /Profile not found/) {
            $self->render(json => { error => 'Profile not found' }, status => 404);
        } else {
            $self->render(json => { 
                error => "Profile update failed: $error"
            }, status => 400);
        }
    };
}

sub delete ($self) {
    my $id = $self->param('id');
    
    eval {
        $self->profile_service->delete_profile($id);
        $self->render(json => { message => 'Profile deleted successfully' });
    } or do {
        my $error = $@;
        if ($error =~ /Invalid profile ID/) {
            $self->render(json => { error => 'Invalid profile ID' }, status => 400);
        } elsif ($error =~ /Profile not found/) {
            $self->render(json => { error => 'Profile not found' }, status => 404);
        } elsif ($error =~ /Cannot delete profile/) {
            $self->render(json => { error => "$error" }, status => 409);
        } else {
            $self->render(json => { error => 'Failed to delete profile' }, status => 500);
        }
    };
}

1;

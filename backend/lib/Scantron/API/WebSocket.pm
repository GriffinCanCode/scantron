package Scantron::API::WebSocket;
use Mojo::Base 'Mojolicious::Controller', -signatures;
use UUID::Tiny ':std';

sub connect ($self) {
    # Set inactivity timeout for WebSocket connections
    $self->inactivity_timeout(300);  # 5 minutes
    
    my $connection_id = create_uuid_as_string(UUID_V4);
    
    $self->app->log->debug("WebSocket connection established: $connection_id");
    
    # Get connection manager and add connection
    my $manager = $self->app->ws_manager;
    $manager->add_connection($self->tx, $connection_id);
    
    # Set up connection finished callback
    $self->on(finish => sub {
        $self->app->log->debug("WebSocket connection finished: $connection_id");
        $manager->remove_connection($connection_id);
    });
}

1;
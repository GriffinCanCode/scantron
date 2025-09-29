package Scantron::WebSocket::ConnectionManager;
use Mojo::Base -base, -signatures;
use Mojo::JSON qw(encode_json decode_json);
use List::Util qw(first);
use Time::HiRes qw(time);

has 'connections' => sub { {} };
has 'subscriptions' => sub { {} };
has 'heartbeat_interval' => 30;

sub add_connection ($self, $tx, $connection_id) {
    $self->connections->{$connection_id} = {
        tx => $tx,
        connected_at => time,
        last_ping => time,
        subscriptions => {}
    };
    
    $self->_setup_connection_handlers($tx, $connection_id);
    
    # Send welcome message
    $self->send_to_connection($connection_id, {
        type => 'welcome',
        connection_id => $connection_id,
        message => 'Connected to Scantron WebSocket'
    });
    
    return $connection_id;
}

sub remove_connection ($self, $connection_id) {
    my $conn = $self->connections->{$connection_id};
    return unless $conn;
    
    # Remove from all subscriptions
    for my $channel (keys %{$conn->{subscriptions}}) {
        $self->unsubscribe_from_channel($connection_id, $channel);
    }
    
    delete $self->connections->{$connection_id};
}

sub get_connection ($self, $connection_id) {
    return $self->connections->{$connection_id};
}

sub subscribe_to_channel ($self, $connection_id, $channel) {
    my $conn = $self->get_connection($connection_id);
    return unless $conn;
    
    # Add to connection's subscriptions
    $conn->{subscriptions}->{$channel} = 1;
    
    # Add to global subscriptions index
    $self->subscriptions->{$channel} //= {};
    $self->subscriptions->{$channel}->{$connection_id} = 1;
    
    $self->send_to_connection($connection_id, {
        type => 'subscription_confirmed',
        channel => $channel,
        message => "Subscribed to $channel"
    });
}

sub unsubscribe_from_channel ($self, $connection_id, $channel) {
    my $conn = $self->get_connection($connection_id);
    return unless $conn;
    
    # Remove from connection's subscriptions
    delete $conn->{subscriptions}->{$channel};
    
    # Remove from global subscriptions index
    if (my $channel_subs = $self->subscriptions->{$channel}) {
        delete $channel_subs->{$connection_id};
        
        # Clean up empty channel
        delete $self->subscriptions->{$channel} unless keys %$channel_subs;
    }
    
    $self->send_to_connection($connection_id, {
        type => 'subscription_cancelled',
        channel => $channel,
        message => "Unsubscribed from $channel"
    });
}

sub broadcast_to_channel ($self, $channel, $message) {
    my $subscribers = $self->subscriptions->{$channel} || {};
    
    for my $connection_id (keys %$subscribers) {
        $self->send_to_connection($connection_id, {
            type => 'broadcast',
            channel => $channel,
            data => $message
        });
    }
}

sub send_to_connection ($self, $connection_id, $message) {
    my $conn = $self->get_connection($connection_id);
    return unless $conn && $conn->{tx};
    
    eval {
        $conn->{tx}->send(encode_json($message));
    };
    
    if ($@) {
        warn "Failed to send WebSocket message to $connection_id: $@";
        $self->remove_connection($connection_id);
    }
}

sub handle_message ($self, $connection_id, $message) {
    my $conn = $self->get_connection($connection_id);
    return unless $conn;
    
    eval {
        my $data = decode_json($message);
        my $type = $data->{type} || '';
        
        if ($type eq 'ping') {
            $conn->{last_ping} = time;
            $self->send_to_connection($connection_id, {
                type => 'pong',
                timestamp => time
            });
        }
        elsif ($type eq 'subscribe') {
            my $channel = $data->{channel};
            if ($channel && $self->_is_valid_channel($channel)) {
                $self->subscribe_to_channel($connection_id, $channel);
            } else {
                $self->send_to_connection($connection_id, {
                    type => 'error',
                    message => 'Invalid channel name'
                });
            }
        }
        elsif ($type eq 'unsubscribe') {
            my $channel = $data->{channel};
            if ($channel) {
                $self->unsubscribe_from_channel($connection_id, $channel);
            }
        }
        else {
            $self->send_to_connection($connection_id, {
                type => 'error',
                message => "Unknown message type: $type"
            });
        }
    };
    
    if ($@) {
        $self->send_to_connection($connection_id, {
            type => 'error',
            message => 'Invalid JSON message'
        });
    }
}

sub cleanup_stale_connections ($self) {
    my $now = time;
    my $timeout = $self->heartbeat_interval * 3; # 3x heartbeat interval
    
    for my $connection_id (keys %{$self->connections}) {
        my $conn = $self->connections->{$connection_id};
        
        if ($now - $conn->{last_ping} > $timeout) {
            warn "Removing stale WebSocket connection: $connection_id";
            $self->remove_connection($connection_id);
        }
    }
}

sub get_stats ($self) {
    my $connections = $self->connections;
    my $subscriptions = $self->subscriptions;
    
    return {
        active_connections => scalar(keys %$connections),
        active_channels => scalar(keys %$subscriptions),
        total_subscriptions => sum(map { scalar(keys %$_) } values %$subscriptions) || 0,
        uptime => time - ($self->{started_at} // time)
    };
}

sub _setup_connection_handlers ($self, $tx, $connection_id) {
    $tx->on(message => sub ($tx, $msg) {
        $self->handle_message($connection_id, $msg);
    });
    
    $tx->on(finish => sub ($tx, $code, $reason) {
        $self->remove_connection($connection_id);
    });
}

sub _is_valid_channel ($self, $channel) {
    # Define valid channel patterns
    return $channel =~ /^(scans|scan\.\w+|profiles|profile\.\w+|system)$/;
}

sub sum (@values) {
    my $sum = 0;
    $sum += $_ for @values;
    return $sum;
}

1;

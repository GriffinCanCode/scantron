package Scantron;
use Mojo::Base 'Mojolicious', -signatures;
use Scantron::Types qw(:all);
use Scantron::Config;
use Scantron::Service::ProfileService;
use Scantron::Service::ScanService;
use Scantron::Service::JobService;
use Scantron::WebSocket::ConnectionManager;

our $VERSION = '0.1.0';

sub startup ($self) {
    # Load configuration
    my $config = Scantron::Config->instance->load;
    $self->config($config);
    
    # Configure application
    $self->secrets([$config->{app}->{secret}]);
    $self->config(hypnotoad => {
        listen => ["http://$config->{app}->{host}:$config->{app}->{port}"],
        workers => $config->{app}->{workers}
    });
    
    # Setup services (dependency injection)
    $self->helper(profile_service => sub { 
        state $service = Scantron::Service::ProfileService->new 
    });
    $self->helper(scan_service => sub { 
        state $service = Scantron::Service::ScanService->new 
    });
    $self->helper(job_service => sub { 
        state $service = Scantron::Service::JobService->new 
    });
    
    # WebSocket manager helper
    $self->helper(ws_manager => sub {
        state $manager = Scantron::WebSocket::ConnectionManager->new
    });
    
    # WebSocket notification helper
    $self->helper(notify_websocket => sub ($c, $channel, $message) {
        $c->ws_manager->broadcast_to_channel($channel, $message);
    });

    # Configure CORS
    if ($config->{security}->{cors}->{enabled}) {
        my $cors = $config->{security}->{cors};
        $self->hook(before_dispatch => sub ($c) {
            my $origins = @{$cors->{origins}} ? join(',', @{$cors->{origins}}) : '*';
            $c->res->headers->header('Access-Control-Allow-Origin' => $origins);
            $c->res->headers->header('Access-Control-Allow-Methods' => join(',', @{$cors->{methods}}));
            $c->res->headers->header('Access-Control-Allow-Headers' => join(',', @{$cors->{headers}}));
        });
    }

    # Handle preflight requests
    $self->routes->options('/*')->to(cb => sub ($c) {
        $c->rendered(204);
    });

    # API routes
    my $api = $self->routes->under('/api/v1');
    
    # Scan management
    $api->get('/scans')->to('API::Scan#list');
    $api->post('/scans')->to('API::Scan#create');
    $api->get('/scans/:id')->to('API::Scan#show');
    $api->delete('/scans/:id')->to('API::Scan#delete');
    $api->post('/scans/:id/start')->to('API::Scan#start');
    $api->post('/scans/:id/stop')->to('API::Scan#stop');

    # Profile management
    $api->get('/profiles')->to('API::Profile#list');
    $api->post('/profiles')->to('API::Profile#create');
    $api->get('/profiles/:id')->to('API::Profile#show');
    $api->put('/profiles/:id')->to('API::Profile#update');
    $api->delete('/profiles/:id')->to('API::Profile#delete');

    # Results
    $api->get('/results/:scan_id')->to('API::Result#list');
    $api->get('/results/:scan_id/export')->to('API::Result#export');

    # Job queue management
    $api->get('/jobs/stats')->to('API::Job#stats');
    $api->get('/jobs/:id')->to('API::Job#show');

    # WebSocket for real-time updates
    $api->websocket('/ws')->to('API::WebSocket#connect');

    # Serve frontend static files
    $self->static->paths->[0] = $self->home->child('../frontend/public');
    $self->routes->get('/')->to(cb => sub ($c) {
        $c->reply->static('index.html');
    });
}

1;

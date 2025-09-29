package Scantron::Config;
use Mojo::Base -base, -signatures;
use Mojo::File qw(path);
use Mojo::Util qw(getopt);
use YAML::XS qw(LoadFile);

has 'config_file' => sub { $ENV{SCANTRON_CONFIG} // 'config.yaml' };
has 'environment' => sub { $ENV{SCANTRON_ENV} // 'development' };

my $instance;

sub instance ($class) {
    $instance //= $class->new;
    return $instance;
}

sub load ($self) {
    my $config = $self->_load_defaults;
    
    # Override with config file if it exists
    if (-f $self->config_file) {
        my $file_config = LoadFile($self->config_file);
        $config = $self->_merge_config($config, $file_config);
    }
    
    # Override with environment-specific config
    my $env_config = $config->{environments}->{$self->environment} // {};
    $config = $self->_merge_config($config, $env_config);
    
    # Override with environment variables
    $config = $self->_apply_env_overrides($config);
    
    return $config;
}

sub _load_defaults ($self) {
    return {
        app => {
            name => 'Scantron',
            version => '0.1.0',
            port => 3000,
            host => '*',
            workers => 4,
            secret => 'scantron-secret-key-change-in-production'
        },
        database => {
            type => 'file',
            data_dir => 'data'
        },
        security => {
            cors => {
                enabled => 1,
                origins => ['*'],
                methods => ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS'],
                headers => ['Content-Type', 'Authorization']
            },
            rate_limit => {
                enabled => 0,
                requests_per_minute => 60
            }
        },
        websocket => {
            heartbeat_interval => 30,
            max_connections => 100
        },
        scanner => {
            max_parallel_jobs => 16,
            max_scan_depth => 1000,
            max_file_size => 10485760, # 10MB
            timeout => 300 # 5 minutes
        },
        path_security => {
            enabled => 1,
            allowed_base_paths => [
                '/tmp/scantron-scans',
                '/opt/scantron/workspace', 
                './workspace',
                '.'  # Current directory for development
            ],
            denied_paths => [qw(
                /etc
                /root
                /home
                /var/log
                /var/lib
                /usr/bin
                /usr/sbin
                /bin
                /sbin
                /boot
                /dev
                /proc
                /sys
            )],
            max_path_depth => 50,
            max_path_length => 4096
        },
        logging => {
            level => 'info',
            file => undef,
            format => '[%T] [%L] %m%n'
        },
        environments => {
            development => {
                app => {
                    port => 3000,
                    secret => 'dev-secret-key'
                },
                logging => {
                    level => 'debug'
                }
            },
            production => {
                app => {
                    workers => 8,
                    secret => undef # Must be set via env var
                },
                security => {
                    cors => {
                        origins => [] # Must be explicitly set
                    },
                    rate_limit => {
                        enabled => 1
                    }
                },
                logging => {
                    level => 'warn',
                    file => 'logs/scantron.log'
                }
            },
            test => {
                app => {
                    port => 0, # Random port for testing
                },
                database => {
                    data_dir => 't/tmp'
                },
                logging => {
                    level => 'error'
                }
            }
        }
    };
}

sub _merge_config ($self, $base, $override) {
    my $merged = { %$base };
    
    for my $key (keys %$override) {
        if (ref $override->{$key} eq 'HASH' && ref $merged->{$key} eq 'HASH') {
            $merged->{$key} = $self->_merge_config($merged->{$key}, $override->{$key});
        } else {
            $merged->{$key} = $override->{$key};
        }
    }
    
    return $merged;
}

sub _apply_env_overrides ($self, $config) {
    # Map environment variables to config paths
    my $env_map = {
        'SCANTRON_PORT' => ['app', 'port'],
        'SCANTRON_HOST' => ['app', 'host'],
        'SCANTRON_SECRET' => ['app', 'secret'],
        'SCANTRON_WORKERS' => ['app', 'workers'],
        'SCANTRON_DATA_DIR' => ['database', 'data_dir'],
        'SCANTRON_LOG_LEVEL' => ['logging', 'level'],
        'SCANTRON_LOG_FILE' => ['logging', 'file'],
        'SCANTRON_CORS_ORIGINS' => ['security', 'cors', 'origins'],
        'SCANTRON_RATE_LIMIT' => ['security', 'rate_limit', 'enabled'],
        'SCANTRON_MAX_PARALLEL_JOBS' => ['scanner', 'max_parallel_jobs'],
        'SCANTRON_SCAN_TIMEOUT' => ['scanner', 'timeout']
    };
    
    for my $env_var (keys %$env_map) {
        next unless defined $ENV{$env_var};
        
        my $path = $env_map->{$env_var};
        my $value = $ENV{$env_var};
        
        # Type conversion
        if ($env_var =~ /_PORT$|_WORKERS$|_JOBS$|_TIMEOUT$/) {
            $value = int($value);
        } elsif ($env_var =~ /_ORIGINS$/) {
            $value = [split /,/, $value];
        } elsif ($env_var =~ /_LIMIT$/) {
            $value = $value ? 1 : 0;
        }
        
        $self->_set_config_value($config, $path, $value);
    }
    
    return $config;
}

sub _set_config_value ($self, $config, $path, $value) {
    my $current = $config;
    my @path = @$path;
    my $last_key = pop @path;
    
    for my $key (@path) {
        $current->{$key} //= {};
        $current = $current->{$key};
    }
    
    $current->{$last_key} = $value;
}

1;

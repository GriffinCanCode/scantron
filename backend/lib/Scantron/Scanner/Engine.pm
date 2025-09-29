package Scantron::Scanner::Engine;
use Mojo::Base -base, -signatures;
use Scantron::Types qw(:all);
use Scantron::Detector;
use Scantron::Utils::PathSecurity;
use Path::Tiny;
use File::Find::Rule;
use Parallel::ForkManager;
use YAML::XS qw(LoadFile);
use JSON::MaybeXS qw(decode_json);
use List::Util qw(min max);

has 'profile' => sub { die 'profile required' };
has 'target' => sub { die 'target required' };
has 'max_workers' => 4;
has 'detector' => sub { Scantron::Detector->new };
has 'path_security' => sub { Scantron::Utils::PathSecurity->new };

sub scan ($self) {
    my $files = $self->_discover_files;
    
    # Perform language detection first
    my $language_detection = $self->_detect_languages();
    
    # Scan files for pattern matches
    my $results = $self->_scan_files($files);
    
    # Calculate statistics
    my $stats = $self->_calculate_stats($files, $results);
    
    # Enhance stats with language detection
    $stats->{language_detection} = $language_detection;
    
    return {
        matches => $results,
        stats => $stats,
        language_detection => $language_detection
    };
}

sub _discover_files ($self) {
    my $target_path = $self->target->{path};
    my $filter = $self->profile->{file_filter};
    
    my $rule = File::Find::Rule->new->file;
    
    # Apply file extensions filter
    if ($filter->{extensions}) {
        my @patterns = map { "*.$_" } @{$filter->{extensions}};
        $rule = $rule->name(@patterns);
    }
    
    # Apply size filter
    if ($filter->{max_size}) {
        $rule = $rule->size("<$filter->{max_size}");
    }
    
    my @files = $rule->in($target_path);
    
    # Apply include patterns (additional filtering on the results)
    if ($filter->{include_patterns}) {
        @files = grep {
            my $file = $_;
            my $basename = path($file)->basename;
            my $dirname = path($file)->dirname;
            
            my $should_include = 0;
            for my $pattern (@{$filter->{include_patterns}}) {
                # Convert glob patterns to regex for filename matching
                my $regex_pattern = $pattern;
                if ($pattern =~ /^\*\./) {
                    # Handle patterns like *.js
                    $regex_pattern = '\\' . $pattern;
                    $regex_pattern =~ s/\\\*/.*?/g;
                    $should_include = 1 if $basename =~ /^$regex_pattern$/;
                } else {
                    # Escape special regex characters except for basic wildcards
                    $regex_pattern = quotemeta($pattern);
                    $regex_pattern =~ s/\\\*/.*?/g;
                    $regex_pattern =~ s/\\\?/./g;
                    
                    # Check both basename and path components
                    $should_include = 1 if ($basename =~ /$regex_pattern/ || 
                                           $file =~ /$regex_pattern/ ||
                                           $dirname =~ /$regex_pattern/);
                }
                last if $should_include;
            }
            $should_include;
        } @files;
    }
    
    # Apply exclude patterns
    if ($filter->{exclude_patterns}) {
        @files = grep {
            my $file = $_;
            my $basename = path($file)->basename;
            my $dirname = path($file)->dirname;
            
            my $should_exclude = 0;
            for my $pattern (@{$filter->{exclude_patterns}}) {
                # Convert glob patterns to regex for filename matching
                my $regex_pattern = $pattern;
                if ($pattern =~ /^\*\./) {
                    # Handle patterns like *.min.js
                    $regex_pattern = '\\' . $pattern;
                    $regex_pattern =~ s/\\\*/.*?/g;
                    $should_exclude = 1 if $basename =~ /^$regex_pattern$/;
                } else {
                    # Escape special regex characters except for basic wildcards
                    $regex_pattern = quotemeta($pattern);
                    $regex_pattern =~ s/\\\*/.*?/g;
                    $regex_pattern =~ s/\\\?/./g;
                    
                    # Check both basename and path components
                    $should_exclude = 1 if ($basename =~ /$regex_pattern/ || 
                                           $file =~ /$regex_pattern/ ||
                                           $dirname =~ /$regex_pattern/);
                }
                last if $should_exclude;
            }
            !$should_exclude;
        } @files;
    }
    
    return \@files;
}

sub _scan_files ($self, $files) {
    my @all_matches;
    my $pm = Parallel::ForkManager->new($self->max_workers);
    
    # Collect results from child processes
    $pm->run_on_finish(sub {
        my ($pid, $exit_code, $ident, $exit_signal, $core_dump, $matches) = @_;
        push @all_matches, @$matches if $matches;
    });
    
    my $chunk_size = min(100, int(@$files / $self->max_workers) + 1);
    
    for my $i (0 .. int(@$files / $chunk_size)) {
        my $start = $i * $chunk_size;
        my $end = min($start + $chunk_size - 1, $#$files);
        next if $start > $#$files;
        
        my @chunk = @$files[$start..$end];
        
        $pm->start and next;
        
        # Child process
        my $matches = $self->_scan_file_chunk(\@chunk);
        $pm->finish(0, $matches);
    }
    
    $pm->wait_all_children;
    
    return \@all_matches;
}

sub _scan_file_chunk ($self, $files) {
    my @matches;
    
    for my $file_path (@$files) {
        # Validate file path for security before reading
        eval { $self->path_security->validate_file_path($file_path) };
        if ($@) {
            warn "Skipping file due to security validation: $file_path - $@";
            next;
        }
        
        my $content = eval { path($file_path)->slurp_utf8 };
        next if $@; # Skip files we can't read
        
        push @matches, @{$self->_scan_content($file_path, $content)};
    }
    
    return \@matches;
}

sub _scan_content ($self, $file_path, $content) {
    my @matches;
    my @lines = split /\n/, $content;
    
    for my $pattern (@{$self->profile->{patterns}}) {
        my $regex = qr/$pattern->{regex}/;
        
        for my $line_num (0 .. $#lines) {
            my $line = $lines[$line_num];
            
            if ($line =~ $regex) {
                push @matches, {
                    file => $file_path,
                    line => $line_num + 1,
                    column => $-[0] + 1,
                    pattern_name => $pattern->{name},
                    content => $line,
                    context => $self->_get_context(\@lines, $line_num)
                };
            }
        }
    }
    
    # Apply extractors if configured
    if ($self->profile->{extractors}) {
        push @matches, @{$self->_apply_extractors($file_path, $content)};
    }
    
    return \@matches;
}

sub _get_context ($self, $lines, $line_num) {
    my $context_size = 3;
    my $start = List::Util::max(0, $line_num - $context_size);
    my $end = List::Util::min($#$lines, $line_num + $context_size);
    
    return [@$lines[$start..$end]];
}

sub _apply_extractors ($self, $file_path, $content) {
    my @matches;
    
    for my $extractor (@{$self->profile->{extractors}}) {
        my $extracted = $self->_extract_data($extractor, $content);
        
        if ($extracted) {
            push @matches, {
                file => $file_path,
                line => 1,
                column => 1,
                pattern_name => "extracted:$extractor->{type}",
                content => $extracted,
                context => []
            };
        }
    }
    
    return \@matches;
}

sub _extract_data ($self, $extractor, $content) {
    my $type = $extractor->{type};
    
    return $self->_extract_yaml($extractor, $content) if $type eq 'yaml';
    return $self->_extract_json($extractor, $content) if $type eq 'json';
    return $self->_extract_env($extractor, $content) if $type eq 'env';
    
    return undef;
}

sub _extract_yaml ($self, $extractor, $content) {
    my $data = eval { YAML::XS::Load($content) };
    return undef if $@;
    
    return $self->_extract_by_path($data, $extractor->{path});
}

sub _extract_json ($self, $extractor, $content) {
    my $data = eval { decode_json($content) };
    return undef if $@;
    
    return $self->_extract_by_path($data, $extractor->{path});
}

sub _extract_env ($self, $extractor, $content) {
    my %env;
    
    for my $line (split /\n/, $content) {
        if ($line =~ /^([A-Z_][A-Z0-9_]*)=(.*)$/) {
            $env{$1} = $2;
        }
    }
    
    return $env{$extractor->{key}} if $extractor->{key};
    return \%env;
}

sub _extract_by_path ($self, $data, $path) {
    my @parts = split /\./, $path;
    my $current = $data;
    
    for my $part (@parts) {
        return undef unless ref $current eq 'HASH' && exists $current->{$part};
        $current = $current->{$part};
    }
    
    return $current;
}

sub _detect_languages ($self) {
    my $target_path = $self->target->{path};
    
    eval {
        # Perform language detection on the target directory
        my $result = $self->detector->detect_and_update_global($target_path);
        
        return {
            primary_language => $result->{primary_language},
            languages => $result->{languages},
            language_count => $result->{language_count},
            detected_at => time(),
            detector_version => $self->detector->version()
        };
    };
    
    if ($@) {
        warn "Language detection failed: $@";
        return {
            primary_language => undef,
            languages => {},
            language_count => 0,
            error => "$@",
            detected_at => time()
        };
    }
}

sub _calculate_stats ($self, $files, $matches) {
    return {
        files_scanned => scalar @$files,
        matches_found => scalar @$matches,
        duration_ms => 0, # Will be set by caller
        errors => 0  # Count of errors, not array of errors
    };
}

1;

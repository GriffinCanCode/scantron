package Scantron::Detector;
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';

use FFI::Platypus;
use JSON::MaybeXS qw(decode_json);
use Carp qw(croak);
use File::Spec;
use Path::Tiny;

our $VERSION = '0.1.0';

# Global FFI instance
my $ffi;
my $detector_initialized = 0;

# Initialize FFI bindings
sub _init_ffi {
    return if $ffi;
    
    $ffi = FFI::Platypus->new( api => 2 );
    
    # Find the detector library
    my $lib_path = _find_detector_lib();
    croak "Detector library not found. Please build the Rust detector module." unless $lib_path;
    
    $ffi->lib($lib_path);
    
    # Define FFI functions
    $ffi->attach( detector_init => [] => 'int' );
    $ffi->attach( detector_detect => ['string'] => 'int' );
    $ffi->attach( detector_detect_with_config => ['string', 'double', 'int', 'uint'] => 'int' );
    $ffi->attach( detector_get_primary_language => [] => 'opaque' );
    $ffi->attach( detector_get_languages_json => [] => 'opaque' );
    $ffi->attach( detector_get_language_percentage => ['string'] => 'double' );
    $ffi->attach( detector_is_detecting => [] => 'int' );
    $ffi->attach( detector_clear => [] => 'int' );
    $ffi->attach( detector_get_language_count => [] => 'int' );
    $ffi->attach( detector_get_language_name => ['uint'] => 'opaque' );
    $ffi->attach( detector_free_string => ['opaque'] => 'void' );
    $ffi->attach( detector_version => [] => 'string' );
}

sub _find_detector_lib {
    my @possible_paths = (
        'detector/target/debug/libdetector.so',
        'detector/target/debug/libdetector.dylib',
        'detector/target/debug/detector.dll',
        'detector/target/release/libdetector.so',
        'detector/target/release/libdetector.dylib',
        'detector/target/release/detector.dll',
        '../detector/target/debug/libdetector.so',
        '../detector/target/debug/libdetector.dylib',
        '../detector/target/release/libdetector.so',
        '../detector/target/release/libdetector.dylib',
    );
    
    for my $path (@possible_paths) {
        my $full_path = File::Spec->rel2abs($path);
        return $full_path if -f $full_path;
    }
    
    return undef;
}

# Public API
sub new ($class, %options) {
    my $self = bless {
        options => \%options,
    }, $class;
    
    _init_ffi();
    $self->_initialize() unless $detector_initialized;
    
    return $self;
}

sub _initialize ($self) {
    my $result = detector_init();
    croak "Failed to initialize language detector (error code: $result)" if $result != 0;
    $detector_initialized = 1;
}

sub detect ($self, $path, %options) {
    croak "Path is required" unless defined $path;
    
    my $abs_path = path($path)->absolute->stringify;
    croak "Path does not exist: $path" unless -e $abs_path;
    
    my $result;
    
    if (%options) {
        my $min_percentage = $options{min_percentage} // 1.0;
        my $include_hidden = $options{include_hidden} ? 1 : 0;
        my $max_depth = $options{max_depth} // 100;
        
        $result = detector_detect_with_config($abs_path, $min_percentage, $include_hidden, $max_depth);
    } else {
        $result = detector_detect($abs_path);
    }
    
    croak "Language detection failed (error code: $result)" if $result != 0;
    
    return $self->_build_result();
}

sub _build_result ($self) {
    my $primary = $self->get_primary_language();
    my $languages = $self->get_languages();
    my $count = $self->get_language_count();
    
    return {
        primary_language => $primary,
        languages => $languages,
        language_count => $count,
        is_detecting => $self->is_detecting(),
    };
}

sub get_primary_language ($self) {
    my $ptr = detector_get_primary_language();
    return undef unless $ptr;
    my $str = $ffi->cast('opaque', 'string', $ptr);
    detector_free_string($ptr);
    return $str;
}

sub get_languages ($self) {
    my $json_ptr = detector_get_languages_json();
    return {} unless $json_ptr;
    
    my $json_str = $ffi->cast('opaque', 'string', $json_ptr);
    detector_free_string($json_ptr);
    
    return {} unless $json_str;
    
    my $data = eval { decode_json($json_str) };
    if ($@) {
        warn "Failed to parse languages JSON: $@";
        return {};
    }
    
    return $data->{languages} || {};
}

sub get_language_percentage ($self, $language) {
    croak "Language name is required" unless defined $language;
    
    # First check if language exists in our current detection
    my $languages = $self->get_languages();
    return undef unless exists $languages->{$language};
    
    my $percentage = detector_get_language_percentage($language);
    return $percentage < 0 ? undef : $percentage;
}

sub get_language_count ($self) {
    my $count = detector_get_language_count();
    return $count >= 0 ? $count : 0;
}

sub get_language_names ($self) {
    my $count = $self->get_language_count();
    my @names;
    
    for my $i (0 .. $count - 1) {
        my $ptr = detector_get_language_name($i);
        if ($ptr) {
            my $name = $ffi->cast('opaque', 'string', $ptr);
            detector_free_string($ptr);
            push @names, $name if $name;
        }
    }
    
    return \@names;
}

sub is_detecting ($self) {
    my $status = detector_is_detecting();
    return $status == 1;
}

sub clear ($self) {
    my $result = detector_clear();
    warn "Failed to clear detector state (error code: $result)" if $result != 0;
    return $result == 0;
}

sub version ($self) {
    return detector_version();
}

# Global language state access (for backward compatibility)
our $LANGUAGE = {};

sub update_global_language_state ($self) {
    my $languages = $self->get_languages();
    my $primary = $self->get_primary_language();
    
    $LANGUAGE = {
        primary => $primary,
        languages => $languages,
        detected_at => time(),
    };
    
    return $LANGUAGE;
}

# Convenience methods for integration with existing scanner
sub detect_and_update_global ($self, $path, %options) {
    my $result = $self->detect($path, %options);
    $self->update_global_language_state();
    return $result;
}

sub get_global_language () {
    return $LANGUAGE;
}

sub get_global_primary_language () {
    return $LANGUAGE->{primary};
}

sub get_global_languages () {
    return $LANGUAGE->{languages} || {};
}

# Utility methods
sub is_language_supported ($self, $language) {
    my $languages = $self->get_languages();
    return exists $languages->{$language};
}

sub get_language_files ($self, $language) {
    my $languages = $self->get_languages();
    return $languages->{$language}->{files} || 0;
}

sub get_language_bytes ($self, $language) {
    my $languages = $self->get_languages();
    return $languages->{$language}->{bytes} || 0;
}

sub get_sorted_languages ($self) {
    my $languages = $self->get_languages();
    
    my @sorted = sort { 
        ($languages->{$b}->{percentage} || 0) <=> ($languages->{$a}->{percentage} || 0) 
    } keys %$languages;
    
    return \@sorted;
}

sub get_language_summary ($self) {
    my $languages = $self->get_languages();
    my $primary = $self->get_primary_language();
    my $count = $self->get_language_count();
    
    my $summary = {
        primary_language => $primary,
        total_languages => $count,
        languages => [],
    };
    
    for my $name ($self->get_sorted_languages()->@*) {
        my $lang = $languages->{$name};
        push $summary->{languages}->@*, {
            name => $name,
            percentage => $lang->{percentage} || 0,
            files => $lang->{files} || 0,
            bytes => $lang->{bytes} || 0,
        };
    }
    
    return $summary;
}

# Integration with Scantron scanner
sub enhance_scan_result ($self, $scan_result) {
    return $scan_result unless ref $scan_result eq 'HASH';
    
    my $languages = $self->get_languages();
    my $primary = $self->get_primary_language();
    
    $scan_result->{language_detection} = {
        primary_language => $primary,
        languages => $languages,
        detected_at => time(),
    };
    
    return $scan_result;
}

1;

=head1 NAME

Scantron::Detector - Language detection using Rust SherlockIO

=head1 SYNOPSIS

    use Scantron::Detector;
    
    my $detector = Scantron::Detector->new();
    
    # Detect languages in a directory
    my $result = $detector->detect('/path/to/project');
    
    # Get primary language
    my $primary = $detector->get_primary_language();
    
    # Get all languages with percentages
    my $languages = $detector->get_languages();
    
    # Update global LANGUAGE state
    $detector->update_global_language_state();
    my $global = Scantron::Detector::get_global_language();

=head1 DESCRIPTION

Scantron::Detector provides Perl bindings to the Rust-based language detection
module using SherlockIO. It offers fast and accurate language detection with
intelligent filtering of non-source files.

=head1 METHODS

=head2 new(%options)

Creates a new detector instance and initializes the Rust library.

=head2 detect($path, %options)

Detects languages in the specified directory path.

Options:
- min_percentage: Minimum percentage threshold (default: 1.0)
- include_hidden: Include hidden files (default: false)
- max_depth: Maximum directory depth (default: 100)

=head2 get_primary_language()

Returns the name of the primary detected language.

=head2 get_languages()

Returns a hashref of all detected languages with their statistics.

=head2 get_language_percentage($language)

Returns the percentage for a specific language.

=head2 clear()

Clears the current detection state.

=head1 GLOBAL STATE

The module maintains a global $LANGUAGE variable for backward compatibility
with existing Scantron code.

=head1 AUTHOR

Scantron Development Team

=head1 LICENSE

Same as Scantron

=cut

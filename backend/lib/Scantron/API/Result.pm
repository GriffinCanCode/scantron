package Scantron::API::Result;
use Mojo::Base 'Mojolicious::Controller', -signatures;
use Scantron::Types qw(:all);
use Scantron::Utils::Store;
use Mojo::JSON qw(encode_json);

has 'store' => sub { Scantron::Utils::Store->new };

sub list ($self) {
    my $scan_id = $self->param('scan_id');
    
    unless (ScanId->check($scan_id)) {
        return $self->render(json => { error => 'Invalid scan ID' }, status => 400);
    }
    
    my $result = $self->store->get_result($scan_id);
    unless ($result) {
        return $self->render(json => { error => 'Results not found' }, status => 404);
    }
    
    $self->render(json => { result => $result });
}

sub export ($self) {
    my $scan_id = $self->param('scan_id');
    my $format = $self->param('format') // 'json';
    
    unless (ScanId->check($scan_id)) {
        return $self->render(json => { error => 'Invalid scan ID' }, status => 400);
    }
    
    my $result = $self->store->get_result($scan_id);
    unless ($result) {
        return $self->render(json => { error => 'Results not found' }, status => 404);
    }
    
    my $scan = $self->store->get_scan($scan_id);
    my $filename = sprintf("scan_%s_%s.%s", 
        $scan->{id}, 
        $scan->{created_at},
        $format
    );
    
    if ($format eq 'csv') {
        my $csv = $self->_export_csv($result);
        $self->res->headers->content_disposition("attachment; filename=\"$filename\"");
        $self->render(text => $csv, format => 'csv');
    } elsif ($format eq 'html') {
        my $html = $self->_export_html($result, $scan);
        $self->res->headers->content_disposition("attachment; filename=\"$filename\"");
        $self->render(text => $html, format => 'html');
    } else {
        # Default JSON export
        $self->res->headers->content_disposition("attachment; filename=\"$filename\"");
        $self->render(json => $result);
    }
}

sub _export_csv ($self, $result) {
    my @csv_lines = ('File,Line,Column,Pattern,Content');
    
    for my $match (@{$result->{matches}}) {
        my $content = $match->{content};
        $content =~ s/"/""/g;  # Escape quotes
        $content = "\"$content\"";
        
        push @csv_lines, join(',', 
            $match->{file},
            $match->{line},
            $match->{column},
            $match->{pattern_name},
            $content
        );
    }
    
    return join("\n", @csv_lines);
}

sub _export_html ($self, $result, $scan) {
    my $matches_count = @{$result->{matches}};
    my $stats = $result->{stats};
    
    my $html = qq{
<!DOCTYPE html>
<html>
<head>
    <title>Scantron Results - $scan->{id}</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; }
        .header { background: #f5f5f5; padding: 20px; border-radius: 5px; margin-bottom: 20px; }
        .stats { display: flex; gap: 20px; margin-bottom: 20px; }
        .stat { background: #e8f4fd; padding: 10px; border-radius: 3px; }
        .matches { border-collapse: collapse; width: 100%; }
        .matches th, .matches td { border: 1px solid #ddd; padding: 8px; text-align: left; }
        .matches th { background: #f2f2f2; }
        .file { font-weight: bold; color: #333; }
        .pattern { color: #666; font-style: italic; }
        .content { font-family: monospace; background: #f9f9f9; }
    </style>
</head>
<body>
    <div class="header">
        <h1>Scantron Results</h1>
        <p>Scan ID: $scan->{id}</p>
        <p>Created: } . localtime($scan->{created_at} / 1000) . qq{</p>
    </div>
    
    <div class="stats">
        <div class="stat">
            <strong>Files Scanned:</strong> $stats->{files_scanned}
        </div>
        <div class="stat">
            <strong>Matches Found:</strong> $stats->{matches_found}
        </div>
        <div class="stat">
            <strong>Duration:</strong> $stats->{duration_ms}ms
        </div>
    </div>
    
    <table class="matches">
        <tr>
            <th>File</th>
            <th>Line</th>
            <th>Pattern</th>
            <th>Content</th>
        </tr>
};
    
    for my $match (@{$result->{matches}}) {
        my $file = $self->_html_escape($match->{file});
        my $pattern = $self->_html_escape($match->{pattern_name});
        my $content = $self->_html_escape($match->{content});
        
        $html .= qq{
        <tr>
            <td class="file">$file</td>
            <td>$match->{line}</td>
            <td class="pattern">$pattern</td>
            <td class="content">$content</td>
        </tr>
        };
    }
    
    $html .= qq{
    </table>
</body>
</html>
    };
    
    return $html;
}

sub _html_escape ($self, $text) {
    $text =~ s/&/&amp;/g;
    $text =~ s/</&lt;/g;
    $text =~ s/>/&gt;/g;
    $text =~ s/"/&quot;/g;
    return $text;
}

1;

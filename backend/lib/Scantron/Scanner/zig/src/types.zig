const std = @import("std");

// Error types
pub const ScannerError = error{
    InitializationFailed,
    PatternCompilationFailed,
    FileReadError,
    InvalidConfiguration,
    OutOfMemory,
    InvalidPath,
    InvalidPattern,
};

pub const Result = ScannerError!void;

// Configuration structure
pub const Config = struct {
    max_file_size: usize = 1024 * 1024, // 1MB default
    max_workers: u32 = 4,
    enable_simd: bool = true,
    cache_enabled: bool = true,
    cache_ttl_seconds: u32 = 3600,
};

// Pattern definition
pub const Pattern = struct {
    name: []const u8,
    regex: []const u8,
    flags: []const u8,
    category: []const u8,

    // Compiled pattern data (internal)
    compiled: ?*anyopaque = null,
};

// Scan request
pub const ScanRequest = struct {
    file_path: []const u8,
    content: []const u8,
    patterns: []Pattern,
    config: Config,

    pub fn new(file_path: []const u8, content: []const u8, patterns: []Pattern) ScanRequest {
        return ScanRequest{
            .file_path = file_path,
            .content = content,
            .patterns = patterns,
            .config = Config{},
        };
    }

    pub fn with_config(self: ScanRequest, config: Config) ScanRequest {
        var result = self;
        result.config = config;
        return result;
    }
};

// Match result
pub const Match = struct {
    file: []const u8,
    line: usize,
    column: usize,
    pattern_name: []const u8,
    content: []const u8,
    context: [][]const u8,
};

// Scan result
pub const ScanResult = struct {
    matches: []Match,
    files_processed: usize,
    duration_ms: u64,

    pub fn deinit(self: *ScanResult, allocator: std.mem.Allocator) void {
        // Free matches and their content
        for (self.matches) |match| {
            allocator.free(match.context);
        }
        allocator.free(self.matches);
    }
};

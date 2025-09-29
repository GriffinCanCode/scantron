// FFI bindings for Perl integration - following Rust detector patterns

const std = @import("std");
const scanner = @import("scanner.zig");
const types = @import("types.zig");
const STATE = @import("state.zig");
const c = std.c;

// Initialize the scanner system
export fn scanner_init() c_int {
    STATE.init() catch |err| {
        std.log.err("Failed to initialize scanner: {}", .{err});
        return 1;
    };
    std.log.debug("Scanner initialized via FFI", .{});
    return 0;
}

// Set patterns from JSON - equivalent to Rust detector's pattern compilation
export fn scanner_compile_patterns(patterns_json: [*:0]const u8) c_int {
    const json_str = std.mem.span(patterns_json);

    STATE.compile_patterns_from_json(json_str) catch |err| {
        std.log.err("Failed to compile patterns: {}", .{err});
        return 1;
    };

    std.log.debug("Patterns compiled successfully", .{});
    return 0;
}

// Scan content - main scanning function
export fn scanner_scan_content(
    file_path: [*:0]const u8,
    content: [*:0]const u8,
    content_len: usize,
) c_int {
    const file_path_str = std.mem.span(file_path);
    const content_slice = content[0..content_len];

    STATE.scan_content(file_path_str, content_slice) catch |err| {
        std.log.err("Failed to scan content: {}", .{err});
        return 1;
    };

    return 0;
}

// Get scan results as JSON - matches Rust detector pattern
export fn scanner_get_results_json() ?[*:0]u8 {
    const json_result = STATE.get_results_json() catch |err| {
        std.log.err("Failed to get results JSON: {}", .{err});
        return null;
    };

    // Allocate C-compatible string
    const c_allocator = std.heap.c_allocator;
    const c_string = c_allocator.dupeZ(u8, json_result) catch return null;

    return c_string.ptr;
}

// Get primary statistics
export fn scanner_get_match_count() c_int {
    return @intCast(STATE.get_match_count());
}

export fn scanner_get_files_processed() c_int {
    return @intCast(STATE.get_files_processed());
}

export fn scanner_get_duration_ms() c_int {
    return @intCast(STATE.get_duration_ms());
}

// Configuration functions - similar to Rust detector_detect_with_config
export fn scanner_set_config(
    max_file_size: usize,
    max_workers: c_int,
    enable_simd: c_int,
) c_int {
    const config = types.Config{
        .max_file_size = max_file_size,
        .max_workers = @intCast(max_workers),
        .enable_simd = enable_simd != 0,
        .cache_enabled = true,
        .cache_ttl_seconds = 3600,
    };

    STATE.set_config(config) catch |err| {
        std.log.err("Failed to set config: {}", .{err});
        return 1;
    };

    return 0;
}

// Clear scanner state - matches Rust detector_clear
export fn scanner_clear() c_int {
    STATE.clear() catch |err| {
        std.log.err("Failed to clear scanner: {}", .{err});
        return 1;
    };
    return 0;
}

// Check if scanning is in progress
export fn scanner_is_scanning() c_int {
    return if (STATE.is_scanning()) 1 else 0;
}

// Free C-allocated strings - matches Rust detector_free_string
export fn scanner_free_string(ptr: ?[*:0]u8) void {
    if (ptr) |p| {
        const c_allocator = std.heap.c_allocator;
        const len = std.mem.len(p);
        c_allocator.free(p[0..len]);
    }
}

// Version information
export fn scanner_version() [*:0]const u8 {
    return "0.1.0";
}

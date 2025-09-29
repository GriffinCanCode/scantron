// Global state management

const std = @import("std");
const scanner = @import("scanner.zig");
const types = @import("types.zig");

var global_allocator: std.mem.Allocator = undefined;
var global_scanner: ?*scanner.Scanner = null;
var global_results: ?types.ScanResult = null;
var is_initialized: bool = false;
var scan_in_progress: bool = false;

// Initialize global state
pub fn init() !void {
    if (is_initialized) return;

    global_allocator = std.heap.c_allocator;

    const config = types.Config{};
    const scanner_instance = try global_allocator.create(scanner.Scanner);
    scanner_instance.* = try scanner.Scanner.init(global_allocator, config);

    global_scanner = scanner_instance;
    is_initialized = true;

    std.log.debug("Scanner state initialized", .{});
}

// Compile patterns from JSON
pub fn compile_patterns_from_json(json_str: []const u8) !void {
    if (!is_initialized) return types.ScannerError.InitializationFailed;

    // Parse JSON patterns
    var parsed = std.json.parseFromSlice(std.json.Value, global_allocator, json_str, .{}) catch return types.ScannerError.PatternCompilationFailed;
    defer parsed.deinit();

    const patterns_array = parsed.value.array;
    var patterns = try global_allocator.alloc(types.Pattern, patterns_array.items.len);

    for (patterns_array.items, 0..) |pattern_obj, i| {
        patterns[i] = types.Pattern{
            .name = try global_allocator.dupe(u8, pattern_obj.object.get("name").?.string),
            .regex = try global_allocator.dupe(u8, pattern_obj.object.get("regex").?.string),
            .flags = if (pattern_obj.object.get("flags")) |f|
                try global_allocator.dupe(u8, f.string)
            else
                try global_allocator.dupe(u8, ""),
            .category = if (pattern_obj.object.get("category")) |c|
                try global_allocator.dupe(u8, c.string)
            else
                try global_allocator.dupe(u8, "general"),
        };
    }

    try global_scanner.?.compile_patterns(patterns);
}

// Scan content
pub fn scan_content(file_path: []const u8, content: []const u8) !void {
    if (!is_initialized) return types.ScannerError.InitializationFailed;

    scan_in_progress = true;
    defer scan_in_progress = false;

    const request = types.ScanRequest.new(file_path, content, &[_]types.Pattern{});

    // Clear previous results
    if (global_results) |*results| {
        results.deinit(global_allocator);
    }

    global_results = try global_scanner.?.scan_content(request);
}

// Get results as JSON
pub fn get_results_json() ![]const u8 {
    if (global_results == null) {
        return try global_allocator.dupe(u8, "{\"matches\": [], \"stats\": {\"files_processed\": 0, \"duration_ms\": 0}}");
    }

    const results = global_results.?;

    // Create JSON manually (in production, use a proper JSON library)
    var json_buffer = std.ArrayList(u8){};
    defer json_buffer.deinit(global_allocator);

    try json_buffer.appendSlice(global_allocator, "{\"matches\": [");

    for (results.matches, 0..) |match, i| {
        if (i > 0) try json_buffer.appendSlice(global_allocator, ", ");

        // Escape JSON strings properly
        try json_buffer.appendSlice(global_allocator, "{\"file\": \"");
        try json_escape_string(global_allocator, &json_buffer, match.file);
        try json_buffer.appendSlice(global_allocator, "\", \"line\": ");
        try std.fmt.format(json_buffer.writer(global_allocator), "{d}", .{match.line});
        try json_buffer.appendSlice(global_allocator, ", \"column\": ");
        try std.fmt.format(json_buffer.writer(global_allocator), "{d}", .{match.column});
        try json_buffer.appendSlice(global_allocator, ", \"pattern_name\": \"");
        try json_escape_string(global_allocator, &json_buffer, match.pattern_name);
        try json_buffer.appendSlice(global_allocator, "\", \"content\": \"");
        try json_escape_string(global_allocator, &json_buffer, match.content);
        try json_buffer.appendSlice(global_allocator, "\"}");
    }

    try json_buffer.appendSlice(global_allocator, "], \"stats\": {");
    try std.fmt.format(json_buffer.writer(global_allocator), "\"files_processed\": {d}, \"duration_ms\": {d}", .{ results.files_processed, results.duration_ms });
    try json_buffer.appendSlice(global_allocator, "}}");

    return json_buffer.toOwnedSlice(global_allocator);
}

// Statistics getters
pub fn get_match_count() usize {
    if (global_results) |results| {
        return results.matches.len;
    }
    return 0;
}

pub fn get_files_processed() usize {
    if (global_results) |results| {
        return results.files_processed;
    }
    return 0;
}

pub fn get_duration_ms() u64 {
    if (global_results) |results| {
        return results.duration_ms;
    }
    return 0;
}

// Configuration
pub fn set_config(config: types.Config) !void {
    if (!is_initialized) return types.ScannerError.InitializationFailed;
    global_scanner.?.config = config;
}

// Clear state
pub fn clear() !void {
    if (!is_initialized) return;

    if (global_results) |*results| {
        results.deinit(global_allocator);
        global_results = null;
    }

    scan_in_progress = false;
}

// Status check
pub fn is_scanning() bool {
    return scan_in_progress;
}

// Helper function to escape JSON strings
fn json_escape_string(allocator: std.mem.Allocator, buffer: *std.ArrayList(u8), str: []const u8) !void {
    for (str) |char| {
        switch (char) {
            '"' => try buffer.appendSlice(allocator, "\\\""),
            '\\' => try buffer.appendSlice(allocator, "\\\\"),
            '\n' => try buffer.appendSlice(allocator, "\\n"),
            '\r' => try buffer.appendSlice(allocator, "\\r"),
            '\t' => try buffer.appendSlice(allocator, "\\t"),
            else => try buffer.append(allocator, char),
        }
    }
}

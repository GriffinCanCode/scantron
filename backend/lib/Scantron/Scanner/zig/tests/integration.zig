// Integration tests for Zig scanner - following Rust detector integration.rs pattern

const std = @import("std");
const scanner = @import("../src/lib.zig");
const testing = std.testing;

// Test content similar to Rust tests
const test_rust_content =
    \\fn main() {
    \\    println!("Hello, world!");
    \\    let x = 42;
    \\    let y = x * 2;
    \\    println!("Result: {}", y);
    \\}
;

const test_js_content =
    \\const express = require('express');
    \\const app = express();
    \\
    \\app.get('/', (req, res) => {
    \\    res.json({ message: 'Hello World!' });
    \\});
    \\
    \\app.listen(3000, () => {
    \\    console.log('Server running on port 3000');
    \\});
;

const test_patterns = [_]scanner.types.Pattern{
    scanner.types.Pattern{
        .name = "console_log",
        .regex = "console\\.log",
        .flags = "g",
        .category = "debug",
    },
    scanner.types.Pattern{
        .name = "println_macro",
        .regex = "println!",
        .flags = "g",
        .category = "debug",
    },
};

test "scanner initialization" {
    try scanner.init();

    const scanner_instance = try scanner.scanner_instance();
    defer scanner_instance.deinit();

    // Test that scanner is properly initialized
    try testing.expect(scanner_instance.config.max_file_size > 0);
    try testing.expect(scanner_instance.config.max_workers > 0);
}

test "pattern compilation" {
    try scanner.init();

    var scanner_instance = try scanner.scanner_instance();
    defer scanner_instance.deinit();

    // Test pattern compilation
    try scanner_instance.compile_patterns(&test_patterns);

    // Verify patterns are compiled
    try testing.expect(scanner_instance.compiled_patterns.len == test_patterns.len);
}

test "content scanning - JavaScript" {
    try scanner.init();

    var scanner_instance = try scanner.scanner_instance();
    defer scanner_instance.deinit();

    try scanner_instance.compile_patterns(&test_patterns);

    const request = scanner.types.ScanRequest.new("test.js", test_js_content, &test_patterns);

    var result = try scanner_instance.scan_content(request);
    defer result.deinit(testing.allocator);

    // Should find console.log matches
    try testing.expect(result.matches.len > 0);
    try testing.expect(result.files_processed == 1);
    try testing.expect(result.duration_ms >= 0);
}

test "content scanning - Rust" {
    try scanner.init();

    var scanner_instance = try scanner.scanner_instance();
    defer scanner_instance.deinit();

    try scanner_instance.compile_patterns(&test_patterns);

    const request = scanner.types.ScanRequest.new("main.rs", test_rust_content, &test_patterns);

    var result = try scanner_instance.scan_content(request);
    defer result.deinit(testing.allocator);

    // Should find println! matches
    try testing.expect(result.matches.len > 0);

    // Check match details
    for (result.matches) |match| {
        try testing.expect(match.line > 0);
        try testing.expect(match.column > 0);
        try testing.expect(match.pattern_name.len > 0);
        try testing.expect(match.content.len > 0);
    }
}

test "empty content scanning" {
    try scanner.init();

    var scanner_instance = try scanner.scanner_instance();
    defer scanner_instance.deinit();

    try scanner_instance.compile_patterns(&test_patterns);

    const request = scanner.types.ScanRequest.new("empty.txt", "", &test_patterns);

    var result = try scanner_instance.scan_content(request);
    defer result.deinit(testing.allocator);

    // Should find no matches
    try testing.expect(result.matches.len == 0);
    try testing.expect(result.files_processed == 1);
}

test "large content performance" {
    try scanner.init();

    var scanner_instance = try scanner.scanner_instance();
    defer scanner_instance.deinit();

    try scanner_instance.compile_patterns(&test_patterns);

    // Generate large content
    const allocator = testing.allocator;
    var large_content = std.ArrayList(u8).init(allocator);
    defer large_content.deinit();

    var i: usize = 0;
    while (i < 1000) : (i += 1) {
        try large_content.appendSlice(test_js_content);
        try large_content.append('\n');
    }

    const request = scanner.types.ScanRequest.new("large.js", large_content.items, &test_patterns);

    const start_time = std.time.milliTimestamp();
    var result = try scanner_instance.scan_content(request);
    const end_time = std.time.milliTimestamp();

    defer result.deinit(testing.allocator);

    // Performance assertions
    const duration = end_time - start_time;
    try testing.expect(duration < 1000); // Should complete under 1 second
    try testing.expect(result.matches.len > 0);

    std.debug.print("Large content scan took {}ms for {} matches\n", .{ duration, result.matches.len });
}

test "configuration changes" {
    try scanner.init();

    var scanner_instance = try scanner.scanner_instance();
    defer scanner_instance.deinit();

    // Test configuration updates
    const new_config = scanner.types.Config{
        .max_file_size = 2 * 1024 * 1024, // 2MB
        .max_workers = 8,
        .enable_simd = false,
        .cache_enabled = false,
        .cache_ttl_seconds = 1800,
    };

    scanner_instance.config = new_config;

    try testing.expect(scanner_instance.config.max_file_size == 2 * 1024 * 1024);
    try testing.expect(scanner_instance.config.max_workers == 8);
    try testing.expect(scanner_instance.config.enable_simd == false);
}

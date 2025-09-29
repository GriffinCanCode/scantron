const std = @import("std");
const types = @import("types.zig");
const config = @import("config.zig");

const Allocator = std.mem.Allocator;

pub const Scanner = struct {
    allocator: Allocator,
    config: types.Config,
    compiled_patterns: []CompiledPattern,

    pub fn init(allocator: Allocator, scanner_config: types.Config) !Scanner {
        return Scanner{
            .allocator = allocator,
            .config = scanner_config,
            .compiled_patterns = &[_]CompiledPattern{},
        };
    }

    pub fn deinit(self: *Scanner) void {
        for (self.compiled_patterns) |pattern| {
            pattern.deinit(self.allocator);
        }
        self.allocator.free(self.compiled_patterns);
    }

    pub fn compile_patterns(self: *Scanner, patterns: []types.Pattern) !void {
        var compiled = std.ArrayList(CompiledPattern){};
        defer compiled.deinit(self.allocator);

        for (patterns) |pattern| {
            const compiled_pattern = try CompiledPattern.init(self.allocator, pattern);
            try compiled.append(self.allocator, compiled_pattern);
        }

        self.compiled_patterns = try compiled.toOwnedSlice(self.allocator);
    }

    pub fn scan_content(self: *Scanner, request: types.ScanRequest) !types.ScanResult {
        const start_time = std.time.milliTimestamp();

        var matches = std.ArrayList(types.Match){};
        defer matches.deinit(self.allocator);

        // Zero-copy line iteration
        var line_iter = std.mem.splitSequence(u8, request.content, "\n");
        var line_num: usize = 1;

        while (line_iter.next()) |line| {
            defer line_num += 1;

            // Process each compiled pattern
            for (self.compiled_patterns) |pattern| {
                if (try self.match_line(line, pattern, line_num)) |_| {
                    // Create full match with context
                    const full_match = try self.create_match_with_context(request.file_path, line, line_num, pattern, request.content);
                    try matches.append(self.allocator, full_match);
                }
            }
        }

        const end_time = std.time.milliTimestamp();

        return types.ScanResult{
            .matches = try matches.toOwnedSlice(self.allocator),
            .files_processed = 1,
            .duration_ms = @intCast(end_time - start_time),
        };
    }

    fn match_line(self: *Scanner, line: []const u8, pattern: CompiledPattern, line_num: usize) !?types.Match {
        // SIMD optimization path
        if (self.config.enable_simd and pattern.has_literal_part) {
            if (try self.simd_match(line, pattern)) |column| {
                return types.Match{
                    .file = "", // Will be filled by caller
                    .line = line_num,
                    .column = column,
                    .pattern_name = pattern.name,
                    .content = line,
                    .context = &[_][]const u8{}, // Will be filled by caller
                };
            }
        }

        // Fallback to regex matching
        return self.regex_match(line, pattern, line_num);
    }

    fn simd_match(self: *Scanner, line: []const u8, pattern: CompiledPattern) !?usize {
        _ = self;

        if (!pattern.has_literal_part) return null;

        // Use SIMD for literal string search when available
        if (std.simd.suggestVectorLength(u8)) |vec_size| {
            return simd_string_search(line, pattern.literal_part, vec_size);
        }

        // Fallback to standard search
        if (std.mem.indexOf(u8, line, pattern.literal_part)) |pos| {
            return pos + 1; // Convert to 1-based column
        }

        return null;
    }

    fn regex_match(self: *Scanner, line: []const u8, pattern: CompiledPattern, line_num: usize) !?types.Match {
        _ = self;
        _ = pattern;
        _ = line;
        _ = line_num;

        // TODO: Implement proper regex matching
        // For now, just literal string matching
        return null;
    }

    fn create_match_with_context(self: *Scanner, file_path: []const u8, line: []const u8, line_num: usize, pattern: CompiledPattern, full_content: []const u8) !types.Match {
        // Extract context lines around the match
        const context = try self.extract_context(full_content, line_num);

        return types.Match{
            .file = file_path,
            .line = line_num,
            .column = 1, // TODO: Calculate actual column
            .pattern_name = pattern.name,
            .content = line,
            .context = context,
        };
    }

    fn extract_context(self: *Scanner, content: []const u8, target_line: usize) ![][]const u8 {
        const context_size = 3;
        var context_lines = std.ArrayList([]const u8){};
        defer context_lines.deinit(self.allocator);

        var line_iter = std.mem.splitSequence(u8, content, "\n");
        var current_line: usize = 1;

        while (line_iter.next()) |line| {
            defer current_line += 1;

            const start_line = if (target_line >= context_size) target_line - context_size else 1;
            const end_line = target_line + context_size;

            if (current_line >= start_line and current_line <= end_line) {
                try context_lines.append(self.allocator, line);
            }

            if (current_line > end_line) break;
        }

        return context_lines.toOwnedSlice(self.allocator);
    }
};

const CompiledPattern = struct {
    name: []const u8,
    literal_part: []const u8,
    has_literal_part: bool,
    // TODO: Add compiled regex when regex library is available

    pub fn init(allocator: Allocator, pattern: types.Pattern) !CompiledPattern {
        // Extract literal parts from regex for SIMD optimization
        const literal = try extract_literal_part(allocator, pattern.regex);

        return CompiledPattern{
            .name = pattern.name,
            .literal_part = literal,
            .has_literal_part = literal.len > 0,
        };
    }

    pub fn deinit(self: CompiledPattern, allocator: Allocator) void {
        if (self.has_literal_part) {
            allocator.free(self.literal_part);
        }
    }
};

fn extract_literal_part(allocator: Allocator, regex: []const u8) ![]const u8 {
    // Simple literal extraction - look for non-special characters
    var literal = std.ArrayList(u8){};
    defer literal.deinit(allocator);

    for (regex) |char| {
        switch (char) {
            'a'...'z', 'A'...'Z', '0'...'9', '_', '-', '.', ' ' => {
                try literal.append(allocator, char);
            },
            else => break, // Stop at first special regex character
        }
    }

    return literal.toOwnedSlice(allocator);
}

fn simd_string_search(haystack: []const u8, needle: []const u8, vec_size: usize) ?usize {
    _ = vec_size;

    // Simplified SIMD search - in real implementation, this would use
    // vectorized instructions for much faster searching
    if (std.mem.indexOf(u8, haystack, needle)) |pos| {
        return pos + 1; // Convert to 1-based column
    }
    return null;
}

const std = @import("std");

// Export main modules
pub const scanner = @import("scanner.zig");
pub const types = @import("types.zig");
pub const config = @import("config.zig");
pub const STATE = @import("state.zig");

// Initialize the scanner system
pub fn init() !void {
    try STATE.init();
}

// Get scanner instance
pub fn scanner_instance() !*scanner.Scanner {
    return STATE.get_scanner();
}

// Version information
pub const VERSION = "0.1.0";

// Re-export FFI functions by comptime including them
comptime {
    _ = @import("ffi.zig");
}

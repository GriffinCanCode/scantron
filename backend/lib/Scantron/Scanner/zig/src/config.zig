const std = @import("std");
const types = @import("types.zig");

// Default configuration values
pub const DEFAULT_MAX_FILE_SIZE: usize = 1024 * 1024; // 1MB
pub const DEFAULT_MAX_WORKERS: u32 = 4;
pub const DEFAULT_ENABLE_SIMD: bool = true;
pub const DEFAULT_CACHE_ENABLED: bool = true;
pub const DEFAULT_CACHE_TTL: u32 = 3600; // 1 hour

// Load configuration from environment variables
pub fn load_from_env() types.Config {
    var config = types.Config{};

    if (std.os.getenv("SCANTRON_MAX_FILE_SIZE")) |env_val| {
        config.max_file_size = std.fmt.parseInt(usize, env_val, 10) catch DEFAULT_MAX_FILE_SIZE;
    }

    if (std.os.getenv("SCANTRON_MAX_WORKERS")) |env_val| {
        config.max_workers = std.fmt.parseInt(u32, env_val, 10) catch DEFAULT_MAX_WORKERS;
    }

    if (std.os.getenv("SCANTRON_ENABLE_SIMD")) |env_val| {
        config.enable_simd = std.mem.eql(u8, env_val, "true") or std.mem.eql(u8, env_val, "1");
    }

    return config;
}

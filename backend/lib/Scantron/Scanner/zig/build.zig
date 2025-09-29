const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // ============================================================================
    // LIBRARY MODULE SETUP - Following Zig 0.15.1+ API
    // ============================================================================

    // Primary library module for Zig-to-Zig imports
    const lib_module = b.addModule("scantron_scanner", .{
        .root_source_file = b.path("src/lib.zig"),
        .target = target,
    });

    // Main library object for FFI with Perl - using addObject for Zig 0.15.1+
    const lib = b.addObject(.{
        .name = "scantron_scanner",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/lib.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });

    // Link C library for FFI
    lib.linkLibC();

    // ============================================================================
    // ARTIFACT INSTALLATION & PACKAGING
    // ============================================================================

    // Install object file to lib/ directory
    const lib_install = b.addInstallArtifact(lib, .{
        .dest_dir = .{ .override = .{ .custom = "lib" } },
    });

    // Create shared library (.so/.dylib/.dll) for FFI integration
    const create_shared_lib = b.step("shared", "Create shared library for FFI");
    const shared_lib_cmd = switch (target.result.os.tag) {
        .macos => b.addSystemCommand(&.{ "cc", "-shared", "-o" }),
        .linux => b.addSystemCommand(&.{ "cc", "-shared", "-o" }),
        .windows => b.addSystemCommand(&.{ "gcc", "-shared", "-o" }),
        else => b.addSystemCommand(&.{ "cc", "-shared", "-o" }),
    };

    const lib_ext = switch (target.result.os.tag) {
        .macos => ".dylib",
        .linux => ".so",
        .windows => ".dll",
        else => ".so",
    };

    shared_lib_cmd.addArg(b.getInstallPath(.lib, b.fmt("libscantron_scanner{s}", .{lib_ext})));
    shared_lib_cmd.addArtifactArg(lib);
    shared_lib_cmd.step.dependOn(&lib_install.step);
    create_shared_lib.dependOn(&shared_lib_cmd.step);

    // ============================================================================
    // TESTING INFRASTRUCTURE
    // ============================================================================

    // Comprehensive test suite
    const lib_tests = b.addTest(.{
        .root_module = lib_module,
    });
    lib_tests.linkLibC();

    const run_lib_tests = b.addRunArtifact(lib_tests);

    const test_step = b.step("test", "Run scanner test suite");
    test_step.dependOn(&run_lib_tests.step);

    // ============================================================================
    // BUILD STEPS & WORKFLOW
    // ============================================================================

    // Build object file only
    const build_lib_step = b.step("lib", "Build object file for Perl FFI");
    build_lib_step.dependOn(&lib_install.step);

    // DEFAULT BUILD TARGET: Complete library with shared lib
    b.getInstallStep().dependOn(&lib_install.step);

    // Auto-generate shared library on default build for Perl FFI
    const create_shared_default = switch (target.result.os.tag) {
        .macos => b.addSystemCommand(&.{ "cc", "-shared", "-o" }),
        .linux => b.addSystemCommand(&.{ "cc", "-shared", "-o" }),
        .windows => b.addSystemCommand(&.{ "gcc", "-shared", "-o" }),
        else => b.addSystemCommand(&.{ "cc", "-shared", "-o" }),
    };
    create_shared_default.addArg(b.getInstallPath(.lib, b.fmt("libscantron_scanner{s}", .{lib_ext})));
    create_shared_default.addArtifactArg(lib);
    create_shared_default.step.dependOn(&lib_install.step);
    b.getInstallStep().dependOn(&create_shared_default.step);
}

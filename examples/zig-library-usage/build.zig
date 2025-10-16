// Build script for Bun library usage example
//
// This demonstrates how to build a Zig project that links against the Bun library.
//
// Usage:
//   zig build
//   zig build run

const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // Create the executable
    const exe = b.addExecutable(.{
        .name = "bun-example",
        .root_source_file = b.path("main.zig"),
        .target = target,
        .optimize = optimize,
    });

    // Path to Bun library (adjust based on where you built Bun)
    // Default assumes you built Bun in debug mode from the repository root
    const bun_root = b.option([]const u8, "bun-root", "Path to Bun repository root") orelse "../..";

    // Determine library name based on build mode
    const lib_name = if (optimize == .Debug) "bun-lib-debug" else "bun-lib";

    // Add include path for bun_api.h
    const src_include_path = b.fmt("{s}/src", .{bun_root});
    exe.addIncludePath(b.path(src_include_path));

    // Add library search path
    const lib_search_path = b.fmt("{s}/build/debug", .{bun_root});
    exe.addLibraryPath(b.path(lib_search_path));

    // Link against the Bun library
    exe.linkSystemLibrary(lib_name);

    // Link libc (required for C API)
    exe.linkLibC();

    // On Linux, link additional required libraries
    if (target.result.os.tag == .linux) {
        exe.linkSystemLibrary("pthread");
        exe.linkSystemLibrary("dl");
        exe.linkSystemLibrary("m");
    }

    // On macOS, link required frameworks
    if (target.result.os.tag == .macos) {
        exe.linkFramework("CoreFoundation");
        exe.linkFramework("Security");
    }

    // Install the executable
    b.installArtifact(exe);

    // Create a run step
    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());

    // Forward command-line arguments
    if (b.args) |args| {
        run_cmd.addArgs(args);
    }

    // Create a "run" step that can be invoked with `zig build run`
    const run_step = b.step("run", "Run the example");
    run_step.dependOn(&run_cmd.step);

    // Create a test step (currently no tests, but shows structure)
    const unit_tests = b.addTest(.{
        .root_source_file = b.path("main.zig"),
        .target = target,
        .optimize = optimize,
    });

    const run_unit_tests = b.addRunArtifact(unit_tests);
    const test_step = b.step("test", "Run unit tests");
    test_step.dependOn(&run_unit_tests.step);
}

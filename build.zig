const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{
        .default_target = .{
            .cpu_model = .baseline,
            .os_tag = .linux,
            .abi = .gnu,
            .glibc_version = .{ .major = 2, .minor = 28, .patch = 0 },
        },
    });
    const optimize = b.standardOptimizeOption(.{});
    const llvm = b.option(std.Build.LazyPath, "llvm", "Folder where LLMVM is installed") orelse b.path("llvm");
    const llvm_c = b.addTranslateC(.{
        .root_source_file = b.path("src/llvm.h"),
        .target = target,
        .optimize = optimize,
    });
    llvm_c.addIncludePath(llvm.path(b, "include"));

    const core = b.createModule(.{
        .root_source_file = b.path("src/lmvm.zig"),
        .target = target,
        .optimize = optimize,
        .link_libcpp = true,
    });
    core.addImport("llvm", llvm_c.createModule());
    core.addIncludePath(llvm.path(b, "include"));
    core.addCSourceFile(.{
        .file = b.path("src/lld.cpp"),
        .flags = &.{ "-std=c++17", "-fno-rtti", "-fno-exceptions"},
    });
    core.addObjectFile(llvm.path(b, "liball.a"));

    const lib = b.addLibrary(.{
        .name = "lmvm",
        .linkage = .dynamic,
        .root_module = core,
        .use_llvm = true,
        .use_lld = true,
    });
    lib.link_gc_sections = true; // drop what nothing uses
    lib.link_z_defs = true; // a missing symbol is an error at compilation time
    lib.setVersionScript(b.path("src/exports.map")); // show only zvm_* outside
    lib.installHeader(b.path("include/lmvm.h"), "lmvm.h");
    b.installArtifact(lib);

    // build check
    const host = b.createModule(.{
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    host.addCSourceFile(.{
        .file = b.path("test/check.c"),
    });
    host.linkLibrary(lib);
    const check = b.addExecutable(.{
        .name = "check",
        .root_module = host,
    });
    b.step("check", "Check that LLVM and LLD answer")
     .dependOn(&b.addRunArtifact(check).step);

    const tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/parser.zig"),
        .target = target,
        .optimize = optimize,
    })});
    b.step("test", "Run the tests").dependOn(&b.addRunArtifact(tests).step);
}

//! Core of the library. For now it only starts LLVM and proves that every part is linked.
const std = @import("std");
const llvm = @import("llvm");

extern fn lld_link(argc: c_int, argv: [*]const [*:0]const u8) c_int;

const gpa = std.heap.c_allocator;

const Vm = struct {
    jit: llvm.LLVMOrcLLJITRef = null,
};

export fn lmvm_new() ?*Vm {
    initTargets();
    const vm = gpa.create(Vm) catch return null;
    vm.* = .{};
    if (failed(llvm.LLVMOrcCreateLLJIT(&vm.jit, null))) {
        gpa.destroy(vm);
        return null;
    }
    return vm;
}

export fn lmvm_free(vm: ?*Vm) void {
    const v = vm orelse return;
    _ = failed(llvm.LLVMOrcDisposeLLJIT(v.jit));
    gpa.destroy(v);
}

/// Temporary: it goes away as soon as there is a language to run.
export fn lmvm_check() c_int {
    initTargets();
    var v: [3]c_uint = undefined;
    llvm.LLVMGetVersion(&v[0], &v[1], &v[2]);
    std.debug.print("LLVM {d}.{d}.{d}\n", .{ v[0], v[1], v[2] });

    for ([_][*:0]const u8{
        "x86_64-linux-gnu",
        "aarch64-linux-gnu",
        "x86_64-windows-gnu",
        "arm64-apple-macosx11.0.0",
    }) |triple| {
        var target: llvm.LLVMTargetRef = null;
        var message: [*c]u8 = null;
        if (llvm.LLVMGetTargetFromTriple(triple, &target, &message) != 0) return 1;
        std.debug.print("compiles for {s}\n", .{triple});
    }
    for ([_][*:0]const u8{ "ld.lld", "lld-link", "ld64.lld" }) |linker| {
        std.debug.print("{s}: ", .{linker});
        if (lld_link(2, &.{ linker, "--version" }) != 0) return 2;
    }
    return 0;
}

var targets_lock: std.atomic.Mutex = .unlocked;
var targets_ready = false;

/// LLVM keeps its targets in global tables: fill them once, whatever thread comes first.
fn initTargets() void {
    while (!targets_lock.tryLock()) std.Thread.yield() catch {};
    defer targets_lock.unlock();
    if (targets_ready) return;
    targets_ready = true;
    inline for (.{ "X86", "AArch64" }) |cpu| {
        inline for (.{ "TargetInfo", "Target", "TargetMC", "AsmPrinter" }) |part| {
            @field(llvm, "LLVMInitialize" ++ cpu ++ part)();
        }
    }
}

fn failed(err: llvm.LLVMErrorRef) bool {
    if (err == null) return false;
    llvm.LLVMConsumeError(err);
    return true;
}
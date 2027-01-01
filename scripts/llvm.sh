#!/bin/sh
# Builds LLVM and LLD once, as static libraries, with Zig as the only compiler.
# Usage: scripts/llvm.sh [folder for sources and temporary files]
set -eu
cd "$(dirname "$0")/.."

version=22.1.8
target=$(uname -m)-linux-gnu.2.28
out=$PWD/llvm
work=${1:-$out/work}

if [ ! -d "$work/llvm-project" ]; then
  git clone --depth 1 --branch "llvmorg-$version" --filter=blob:none --sparse \
    https://github.com/llvm/llvm-project.git "$work/llvm-project"
fi
git -C "$work/llvm-project" sparse-checkout set llvm lld cmake third-party libunwind

cmake -S "$work/llvm-project/llvm" -B "$work/build" -G Ninja \
  -DCMAKE_BUILD_TYPE=MinSizeRel \
  -DCMAKE_INSTALL_PREFIX="$out" \
  -DCMAKE_C_COMPILER="zig;cc;-target;$target;-fno-sanitize=all" \
  -DCMAKE_CXX_COMPILER="zig;c++;-target;$target;-fno-sanitize=all" \
  -DCMAKE_ASM_COMPILER="zig;cc;-target;$target" \
  -DLLVM_ENABLE_PROJECTS=lld \
  -DLLVM_TARGETS_TO_BUILD="X86;AArch64" \
  -DLLVM_ENABLE_ZLIB=OFF -DLLVM_ENABLE_ZSTD=OFF -DLLVM_ENABLE_LIBXML2=OFF \
  -DLLVM_ENABLE_LIBEDIT=OFF -DLLVM_ENABLE_LIBPFM=OFF -DLLVM_ENABLE_PLUGINS=OFF \
  -DLLVM_ENABLE_BINDINGS=OFF -DLLVM_ENABLE_CRASH_OVERRIDES=OFF -DLLVM_ENABLE_BACKTRACES=OFF \
  -DLLVM_BUILD_TOOLS=OFF -DLLVM_BUILD_UTILS=OFF -DLLD_BUILD_TOOLS=OFF \
  -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_BENCHMARKS=OFF \
  -DLLVM_INCLUDE_EXAMPLES=OFF -DLLVM_INCLUDE_DOCS=OFF
cmake --build "$work/build" --target install

# One archive with everything, so that build.zig has a single file to link.
rm -f "$out/liball.a"
zig ar qLcs "$out/liball.a" "$out"/lib/*.a
echo "LLVM $version is ready in $out. You can delete $work."
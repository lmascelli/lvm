#include <lld/Common/Driver.h>
#include <llvm/Support/raw_ostream.h>
#include <mutex>

LLD_HAS_DRIVER(elf)    // Linux
LLD_HAS_DRIVER(coff)   // Windows
LLD_HAS_DRIVER(macho)  // macOS

// LLD keeps global state: two links at the same time would crash the process.
static std::mutex one_at_a_time;

// The first argument picks the linker: ld.lld, lld-link or ld64.lld.
extern "C" int lld_link(int argc, const char **argv) {
    std::lock_guard<std::mutex> hold(one_at_a_time);

    const lld::DriverDef drivers[] = {
        {lld::Gnu, &lld::elf::link},
        {lld::WinLink, &lld::coff::link},
        {lld::Darwin, &lld::macho::link}
    };

    lld::Result r = lld::lldMain(llvm::ArrayRef<const char *>(argv, argc),
                                 llvm::outs(),
                                 llvm::errs(),
                                 drivers);
    llvm::outs().flush();
    return r.canRunAgain ? r.retCode : -1;
}
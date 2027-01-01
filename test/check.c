#include <stdio.h>
#include <lmvm.h>

int main(void) {
    lmvm *v = lmvm_new();
    int bad = v ? lmvm_check() : -1;
    lmvm_free(v);
    puts(bad ? "something is missing" : "everything is linked");
    return bad != 0;
}
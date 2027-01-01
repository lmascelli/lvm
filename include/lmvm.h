#ifndef LMVM_H
#define LMVM_H

#ifdef __cplusplus
extern "C" {
#endif

typedef struct lmvm lmvm;

lmvm *lmvm_new(void); /* NULL ON FAILURE */
void lmvm_free(lmvm *);

/* Temporary: lists what is inside. 0 if everything answers. */
int lmvm_check(void);

#ifdef __cplusplus
}
#endif

#endif
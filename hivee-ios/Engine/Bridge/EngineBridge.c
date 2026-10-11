// Haskell RTS settings adapted from SimpleX Chat hs_init.c.
// Copyright © 2023 SimpleX Chat. All rights reserved.
#include "EngineBridge.h"
#if TARGET_OS_IOS
#include <pthread.h>
extern void hs_init_with_rtsopts(int *argc, char **argv[]);
static pthread_once_t runtime_once = PTHREAD_ONCE_INIT;
static void initialize_runtime(void) {
    int argc = 5;
    char *argv[] = { "hivee", "+RTS", "-A64m", "-H64m", "-xn", 0 };
    char **pargv = argv;
    hs_init_with_rtsopts(&argc, &pargv);
}
void hivee_haskell_init(void) { pthread_once(&runtime_once, initialize_runtime); }
#endif

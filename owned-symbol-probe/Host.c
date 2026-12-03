#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>

typedef void (*ObserveFn)(void);
typedef uint32_t (*CountFn)(void);

int main(int argc, char **argv)
{
    if (argc != 2)
        return 1;

    void *handle = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);

    if (!handle) {
        fprintf(stderr, "%s\n", dlerror());
        return 2;
    }

    ObserveFn observe =
        (ObserveFn)dlsym(handle, "ProbeObserve");

    CountFn count =
        (CountFn)dlsym(handle, "ProbeCount");

    if (!observe || !count) {
        dlclose(handle);
        return 3;
    }

    printf("INITIAL COUNT: %u\n", count());

    if (count() != 0)
        return 4;

    for (uint32_t i = 1; i <= 3; ++i) {
        observe();

        printf("CALL %u COUNT: %u\n", i, count());

        if (count() != i)
            return 5;
    }

    dlerror();

    void *missing =
        dlsym(handle, "ProbeMissingSymbol");

    const char *error = dlerror();

    if (missing != NULL || error == NULL)
        return 6;

    puts("MISSING SYMBOL HANDLING: PASS");

    dlclose(handle);

    puts("ALL TESTS PASSED");
    return 0;
}

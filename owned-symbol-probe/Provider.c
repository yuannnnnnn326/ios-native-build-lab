#include <stdint.h>

static uint32_t calls = 0;

__attribute__((visibility("default")))
void ProbeObserve(void)
{
    ++calls;
}

__attribute__((visibility("default")))
uint32_t ProbeCount(void)
{
    return calls;
}

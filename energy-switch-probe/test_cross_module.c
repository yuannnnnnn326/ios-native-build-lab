#include "EnergySwitch.h"
#include <assert.h>
#include <stdio.h>

extern uint32_t YYGConsumerRead(void);

int main(void) {
    assert(YYGConsumerRead() == 0);

    for (int i = 0; i < 1000; i++) {
        YYGEnergySwitchSet(1);
        assert(YYGConsumerRead() == 1);

        YYGEnergySwitchSet(0);
        assert(YYGConsumerRead() == 0);
    }

    puts("CROSS MODULE TEST PASSED");
    return 0;
}

#include "EnergySwitch.h"
#include <assert.h>
#include <stdio.h>

int main(void) {
    assert(YYGEnergySwitchGet() == 0);

    for (int i = 0; i < 1000; i++) {
        YYGEnergySwitchSet(1);
        assert(YYGEnergySwitchGet() == 1);

        YYGEnergySwitchSet(0);
        assert(YYGEnergySwitchGet() == 0);
    }

    puts("SWITCH TEST PASSED");
    return 0;
}

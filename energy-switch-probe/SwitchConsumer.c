#include "EnergySwitch.h"

__attribute__((visibility("default")))
uint32_t YYGConsumerRead(void) {
    return YYGEnergySwitchGet();
}

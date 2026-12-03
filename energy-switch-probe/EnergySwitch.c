#include "EnergySwitch.h"
#include <stdatomic.h>

static atomic_uint enabled = ATOMIC_VAR_INIT(0);

uint32_t YYGEnergySwitchGet(void) {
    return atomic_load(&enabled);
}

void YYGEnergySwitchSet(uint32_t value) {
    atomic_store(&enabled, value != 0);
}

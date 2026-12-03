#ifndef YYG_ENERGY_SWITCH_H
#define YYG_ENERGY_SWITCH_H

#include <stdint.h>

__attribute__((visibility("default")))
uint32_t YYGEnergySwitchGet(void);

__attribute__((visibility("default")))
void YYGEnergySwitchSet(uint32_t enabled);

#endif

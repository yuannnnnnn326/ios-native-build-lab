#ifndef YYG_ENERGY_READER_H
#define YYG_ENERGY_READER_H

#include <stdint.h>

typedef enum {
    YYGEnergyReadOK,
    YYGEnergyRuntimeUnavailable,
    YYGEnergyContextUnavailable,
    YYGEnergySignatureMismatch,
    YYGEnergyNoUniqueRoot,
    YYGEnergyInvocationFailed,
} YYGEnergyResult;

YYGEnergyResult YYGReadCurrentEnergy(const char *frameworkPath, int32_t *value);

#endif

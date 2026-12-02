#ifndef YYG_ENERGY_READER_H
#define YYG_ENERGY_READER_H

#include <stdbool.h>
#include <stdint.h>

typedef enum {
    YYGEnergyReadOK,
    YYGEnergyRuntimeUnavailable,
    YYGEnergyContextUnavailable,
    YYGEnergySignatureMismatch,
    YYGEnergyNoUniqueRoot,
    YYGEnergyInvocationFailed,
    YYGEnergyWriteAlreadyAttempted,
    YYGEnergyWriteStale,
    YYGEnergySetterUnavailable,
    YYGEnergySetterException,
    YYGEnergyReadbackFailed,
    YYGEnergyReadbackMismatch,
} YYGEnergyResult;

typedef struct {
    int32_t value;
    int32_t instanceID; // Zero when identity could not be established.
} YYGEnergyObservation;

typedef struct {
    YYGEnergyObservation before;
    int32_t target;
} YYGEnergyChange;

typedef struct {
    YYGEnergyObservation last;
    YYGEnergyChange change;
} YYGEnergyTrial;

void YYGEnergyObserve(YYGEnergyTrial *trial, YYGEnergyObservation observed);
bool YYGEnergyChangeMatches(YYGEnergyChange change, YYGEnergyObservation observed);
YYGEnergyResult YYGReadCurrentEnergy(const char *frameworkPath, YYGEnergyObservation *observed);
YYGEnergyResult YYGIncreaseEnergyOnce(const char *frameworkPath, YYGEnergyChange change,
                                     int32_t *readback, bool *hasReadback);
bool YYGEnergyWriteAttempted(void);

#endif

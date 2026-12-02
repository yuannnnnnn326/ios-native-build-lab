#include "EnergyReader.h"

bool YYGEnergyChangeMatches(YYGEnergyChange change, YYGEnergyObservation observed) {
    return observed.instanceID != 0 && observed.instanceID == change.before.instanceID &&
           observed.value == change.before.value && observed.value >= 0 &&
           observed.value < INT32_MAX && change.target == observed.value + 1;
}

void YYGEnergyObserve(YYGEnergyTrial *trial, YYGEnergyObservation observed) {
    if (YYGEnergyChangeMatches(trial->change, observed)) return;

    YYGEnergyChange candidate = {observed, trial->last.value};
    trial->change = (YYGEnergyChange){0};
    if (trial->last.instanceID == observed.instanceID && YYGEnergyChangeMatches(candidate, observed)) {
        trial->change = candidate;
    }
    trial->last = observed;
}

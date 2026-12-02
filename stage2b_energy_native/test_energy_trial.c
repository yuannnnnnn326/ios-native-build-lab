#include "EnergyReader.h"

#include <assert.h>
#include <stdio.h>

int main(void) {
    YYGEnergyTrial trial = {0};
    const YYGEnergyObservation before = {10, -11};
    const YYGEnergyObservation spent = {9, -11};
    YYGEnergyObserve(&trial, before);
    assert(trial.change.before.instanceID == 0);
    YYGEnergyObserve(&trial, spent);
    assert(trial.change.target == 10 && YYGEnergyChangeMatches(trial.change, spent));
    YYGEnergyObserve(&trial, spent);
    assert(YYGEnergyChangeMatches(trial.change, spent));
    assert(!YYGEnergyChangeMatches(trial.change, before));
    assert(!YYGEnergyChangeMatches(trial.change, (YYGEnergyObservation){9, -12}));
    YYGEnergyObserve(&trial, (YYGEnergyObservation){8, -12});
    assert(trial.change.before.instanceID == 0);

    trial = (YYGEnergyTrial){0};
    YYGEnergyObserve(&trial, before);
    YYGEnergyObserve(&trial, (YYGEnergyObservation){8, -11});
    assert(trial.change.before.instanceID == 0);
    YYGEnergyObserve(&trial, (YYGEnergyObservation){7, 0});
    assert(trial.change.before.instanceID == 0);
    assert(!YYGEnergyChangeMatches((YYGEnergyChange){{INT32_MAX, 1}, INT32_MIN},
                                   (YYGEnergyObservation){INT32_MAX, 1}));
    assert(!YYGEnergyChangeMatches((YYGEnergyChange){{-1, 1}, 0}, (YYGEnergyObservation){-1, 1}));

    trial = (YYGEnergyTrial){0};
    YYGEnergyObserve(&trial, (YYGEnergyObservation){1, 42});
    YYGEnergyObserve(&trial, (YYGEnergyObservation){0, 42});
    assert(YYGEnergyChangeMatches(trial.change, (YYGEnergyObservation){0, 42}) && trial.change.target == 1);
    puts("Energy observation tests passed");
    return 0;
}

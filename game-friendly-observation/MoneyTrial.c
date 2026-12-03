#include "MoneyReader.h"

bool YYGMoneyChangeMatches(
    YYGMoneyChange change,
    YYGMoneyObservation observed
) {
    return observed.instanceID != 0 &&
           observed.instanceID == change.before.instanceID &&
           observed.value == change.before.value &&
           observed.value >= 0 &&
           observed.value <= INT32_MAX - 100 &&
           change.target == observed.value + 100;
}

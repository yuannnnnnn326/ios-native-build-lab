#include "MoneyReader.h"

bool YYGMoneyChangeMatches(
    YYGMoneyChange change,
    YYGMoneyObservation observed
) {
    return observed.instanceID != 0 &&
           observed.instanceID == change.before.instanceID &&
           observed.value == change.before.value &&
           observed.value >= 0 &&
           change.target > observed.value;
}


bool YYGMoneyTargetForAmount(
    int32_t balance, int32_t amount, int32_t *target
) {
    if (target == 0 || balance < 0 || amount <= 0 ||
        balance > INT32_MAX - amount)
        return false;

    *target = balance + amount;
    return true;
}

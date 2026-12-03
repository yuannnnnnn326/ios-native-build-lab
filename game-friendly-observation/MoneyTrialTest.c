
#include "MoneyReader.h"
#include <assert.h>
#include <stdio.h>

int main(void) {
    YYGMoneyObservation before = {500, 42};
    YYGMoneyChange change = {before, 600};

    assert(YYGMoneyChangeMatches(change, before));
    assert(!YYGMoneyChangeMatches(
        change, (YYGMoneyObservation){501, 42}));
    assert(!YYGMoneyChangeMatches(
        change, (YYGMoneyObservation){500, 43}));
    assert(!YYGMoneyChangeMatches(
        change, (YYGMoneyObservation){500, 0}));

    change = (YYGMoneyChange){{0, 42}, 100};
    assert(YYGMoneyChangeMatches(change, change.before));

    change = (YYGMoneyChange){{-1, 42}, 99};
    assert(!YYGMoneyChangeMatches(change, change.before));

    change = (YYGMoneyChange){
        {INT32_MAX - 100, 42}, INT32_MAX};
    assert(YYGMoneyChangeMatches(change, change.before));

    change = (YYGMoneyChange){{INT32_MAX, 42}, 0};
    assert(!YYGMoneyChangeMatches(change, change.before));

    change = (YYGMoneyChange){{500, 42}, 601};
    assert(!YYGMoneyChangeMatches(change, change.before));

    puts("9 MONEY TESTS PASSED");
    return 0;
}

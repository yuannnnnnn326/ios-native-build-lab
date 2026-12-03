#include "MoneyReader.h"

#ifdef YYG_LOCAL_TEST
__declspec(dllexport)
#endif
int YYGTestMoneyRules(void) {
    int passed = 0;

#define CHECK(expr) do { \
    if (!(expr)) return -__LINE__; \
    ++passed; \
} while (0)

    YYGMoneyObservation before = {500, 42};
    YYGMoneyChange change = {before, 600};

    CHECK(YYGMoneyChangeMatches(change, before));
    CHECK(!YYGMoneyChangeMatches(
        change, (YYGMoneyObservation){501, 42}));
    CHECK(!YYGMoneyChangeMatches(
        change, (YYGMoneyObservation){500, 43}));
    CHECK(!YYGMoneyChangeMatches(
        change, (YYGMoneyObservation){500, 0}));

    change.target = 601;
    CHECK(YYGMoneyChangeMatches(change, before));

    change.target = 1500;
    CHECK(YYGMoneyChangeMatches(change, before));

    change.target = 10500;
    CHECK(YYGMoneyChangeMatches(change, before));

    change.target = 500;
    CHECK(!YYGMoneyChangeMatches(change, before));

    change.target = 499;
    CHECK(!YYGMoneyChangeMatches(change, before));

    change = (YYGMoneyChange){{0, 42}, 1};
    CHECK(YYGMoneyChangeMatches(change, change.before));

    change = (YYGMoneyChange){{-1, 42}, 99};
    CHECK(!YYGMoneyChangeMatches(change, change.before));

    change = (YYGMoneyChange){
        {INT32_MAX - 1, 42}, INT32_MAX};
    CHECK(YYGMoneyChangeMatches(change, change.before));

    change = (YYGMoneyChange){{INT32_MAX, 42}, 0};
    CHECK(!YYGMoneyChangeMatches(change, change.before));

    int32_t target = -1;

    CHECK(YYGMoneyTargetForAmount(500, 100, &target)
          && target == 600);

    CHECK(YYGMoneyTargetForAmount(600, 1000, &target)
          && target == 1600);

    CHECK(YYGMoneyTargetForAmount(1600, 10000, &target)
          && target == 11600);

    CHECK(YYGMoneyTargetForAmount(11600, 37, &target)
          && target == 11637);

    target = -1;

    CHECK(!YYGMoneyTargetForAmount(500, 0, &target)
          && target == -1);

    CHECK(!YYGMoneyTargetForAmount(500, -1, &target)
          && target == -1);

    CHECK(!YYGMoneyTargetForAmount(-1, 100, &target)
          && target == -1);

    CHECK(!YYGMoneyTargetForAmount(
        INT32_MAX, 1, &target) && target == -1);

    CHECK(!YYGMoneyTargetForAmount(
        1, INT32_MAX, &target) && target == -1);

    CHECK(!YYGMoneyTargetForAmount(500, 100, 0));

    CHECK(YYGMoneyTargetForAmount(
        INT32_MAX - 1, 1, &target)
        && target == INT32_MAX);

    CHECK(YYGMoneyTargetForAmount(
        0, INT32_MAX, &target)
        && target == INT32_MAX);

#undef CHECK
    return passed;
}

#ifndef YYG_LOCAL_TEST
#include <stdio.h>

int main(void) {
    int result = YYGTestMoneyRules();

    if (result < 0) {
        printf("FAILED AT LINE %d\n", -result);
        return 1;
    }

    printf("%d MONEY TESTS PASSED\n", result);
    return result == 25 ? 0 : 1;
}
#endif

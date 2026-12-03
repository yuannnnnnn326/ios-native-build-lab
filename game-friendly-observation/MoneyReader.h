#ifndef YYG_MONEY_READER_H
#define YYG_MONEY_READER_H

#include <stdbool.h>
#include <stdint.h>

typedef enum {
    YYGMoneyReadOK,
    YYGMoneyRuntimeUnavailable,
    YYGMoneyContextUnavailable,
    YYGMoneySignatureMismatch,
    YYGMoneyNoUniqueRoot,
    YYGMoneyInvocationFailed,
    YYGMoneyWriteAlreadyAttempted,
    YYGMoneyWriteStale,
    YYGMoneySetterUnavailable,
    YYGMoneySetterException,
    YYGMoneyReadbackFailed,
    YYGMoneyReadbackMismatch,
} YYGMoneyResult;

typedef struct {
    int32_t value;
    int32_t instanceID; // Zero when identity could not be established.
} YYGMoneyObservation;

typedef struct {
    YYGMoneyObservation before;
    int32_t target;
} YYGMoneyChange;

typedef struct {
    YYGMoneyObservation last;
    YYGMoneyChange change;
} YYGMoneyTrial;

void YYGMoneyObserve(YYGMoneyTrial *trial, YYGMoneyObservation observed);
bool YYGMoneyChangeMatches(YYGMoneyChange change, YYGMoneyObservation observed);
YYGMoneyResult YYGReadCurrentMoney(const char *frameworkPath, YYGMoneyObservation *observed);
YYGMoneyResult YYGIncreaseMoneyOnce(const char *frameworkPath, YYGMoneyChange change,
                                     int32_t *readback, bool *hasReadback);
bool YYGMoneyWriteAttempted(void);

#endif

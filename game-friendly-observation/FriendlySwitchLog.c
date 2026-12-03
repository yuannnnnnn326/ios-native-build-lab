#include "FriendlySwitchObserver.h"
#include <os/log.h>

#ifndef YYG_FRIENDLY_BUILD_ID
#error An explicit build identifier is required
#endif

void YYGLogFriendlySwitch(uint32_t sequence, uint32_t enabled)
{
    os_log_with_type(OS_LOG_DEFAULT, OS_LOG_TYPE_DEFAULT,
                     "YYG_2B_FRIENDLY_SWITCH build=" YYG_FRIENDLY_BUILD_ID " seq=%{public}u enabled=%{public}u",
                     (unsigned int)sequence, (unsigned int)enabled);
}

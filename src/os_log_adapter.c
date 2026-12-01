#include <os/log.h>
#include "build_id.h"

__attribute__((visibility("hidden")))
void stage0n_emit_log(void)
{
    os_log(OS_LOG_DEFAULT, STAGE0N_MESSAGE);
}

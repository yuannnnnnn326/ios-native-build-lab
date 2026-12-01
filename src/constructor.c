__attribute__((visibility("hidden"))) void stage0n_emit_log(void);

__attribute__((constructor))
static void stage0n_constructor(void)
{
    stage0n_emit_log();
}

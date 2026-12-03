#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <stdint.h>

typedef uint32_t (*ReadFn)(void);

__attribute__((visibility("default")))
uint32_t YYGConsumerRead(void)
{
    @autoreleasepool {
        NSString *path =
            [NSBundle.mainBundle.privateFrameworksPath
             stringByAppendingPathComponent:
             @"EnergySwitch.framework/EnergySwitch"];

        if (path.length == 0)
            return 2;

        void *handle = dlopen(
            path.fileSystemRepresentation,
            RTLD_NOW | RTLD_LOCAL
        );

        if (!handle) {
            NSLog(@"YYG_SYMBOL_IOS LOAD FAILED");
            return 2;
        }

        dlerror();

        ReadFn readSwitch =
            (ReadFn)dlsym(handle, "YYGEnergySwitchGet");

        if (!readSwitch || dlerror() != NULL) {
            dlclose(handle);
            NSLog(@"YYG_SYMBOL_IOS LOOKUP FAILED");
            return 2;
        }

        dlerror();

        void *missing =
            dlsym(handle, "YYGNonexistentProbeSymbol");

        const char *error = dlerror();

        if (missing != NULL || error == NULL) {
            dlclose(handle);
            return 2;
        }

        uint32_t value = readSwitch();

        dlclose(handle);

        NSLog(@"YYG_SYMBOL_IOS PASS value=%u", value);

        return value;
    }
}

#include "EnergyReader.h"

#include <dlfcn.h>
#include <pthread.h>
#include <stdbool.h>
#include <stddef.h>
#include <string.h>

typedef struct Il2CppDomain Il2CppDomain;
typedef struct Il2CppAssembly Il2CppAssembly;
typedef struct Il2CppImage Il2CppImage;
typedef struct Il2CppClass Il2CppClass;
typedef struct Il2CppType Il2CppType;
typedef struct MethodInfo MethodInfo;
typedef struct PropertyInfo PropertyInfo;
typedef struct Il2CppObject Il2CppObject;
typedef struct Il2CppArray Il2CppArray;
typedef struct Il2CppReflectionType Il2CppReflectionType;
typedef struct Il2CppString Il2CppString;
typedef struct Il2CppException Il2CppException;
typedef struct Il2CppThread Il2CppThread;

#define YYG_RUNTIME_APIS(X) \
    X(domain_get, Il2CppDomain *, (void)) \
    X(domain_get_assemblies, const Il2CppAssembly **, (const Il2CppDomain *, size_t *)) \
    X(assembly_get_image, const Il2CppImage *, (const Il2CppAssembly *)) \
    X(image_get_name, const char *, (const Il2CppImage *)) \
    X(get_corlib, const Il2CppImage *, (void)) \
    X(thread_current, Il2CppThread *, (void)) \
    X(class_from_name, Il2CppClass *, (const Il2CppImage *, const char *, const char *)) \
    X(class_from_type, Il2CppClass *, (const Il2CppType *)) \
    X(class_get_type, const Il2CppType *, (Il2CppClass *)) \
    X(type_get_object, Il2CppReflectionType *, (const Il2CppType *)) \
    X(class_get_methods, const MethodInfo *, (Il2CppClass *, void **)) \
    X(class_get_property_from_name, const PropertyInfo *, (Il2CppClass *, const char *)) \
    X(property_get_get_method, const MethodInfo *, (const PropertyInfo *)) \
    X(method_get_name, const char *, (const MethodInfo *)) \
    X(method_get_flags, uint32_t, (const MethodInfo *, uint32_t *)) \
    X(method_get_return_type, const Il2CppType *, (const MethodInfo *)) \
    X(method_get_param_count, uint32_t, (const MethodInfo *)) \
    X(method_get_param, const Il2CppType *, (const MethodInfo *, uint32_t)) \
    X(class_is_assignable_from, bool, (Il2CppClass *, Il2CppClass *)) \
    X(object_get_class, Il2CppClass *, (Il2CppObject *)) \
    X(runtime_invoke, Il2CppObject *, (const MethodInfo *, void *, void **, Il2CppException **)) \
    X(object_unbox, void *, (Il2CppObject *)) \
    X(array_length, uintptr_t, (Il2CppArray *)) \
    X(string_length, int32_t, (Il2CppString *)) \
    X(string_chars, uint16_t *, (Il2CppString *))

typedef struct {
#define YYG_DECLARE(name, result, args) result (*name) args;
    YYG_RUNTIME_APIS(YYG_DECLARE)
#undef YYG_DECLARE
} YYGApi;

static bool YYGResolve(void *image, YYGApi *api) {
#define YYG_LOOKUP(name, result, args) \
    api->name = (result (*) args)dlsym(image, "il2cpp_" #name); \
    if (api->name == NULL) return false;
    YYG_RUNTIME_APIS(YYG_LOOKUP)
#undef YYG_LOOKUP
    return true;
}

static const Il2CppImage *YYGFindImage(const YYGApi *api, const Il2CppDomain *domain, const char *name) {
    size_t count = 0;
    const Il2CppAssembly **assemblies = api->domain_get_assemblies(domain, &count);
    const Il2CppImage *match = NULL;
    if (assemblies == NULL || count > 2048) return NULL;
    for (size_t i = 0; i < count; i++) {
        const Il2CppImage *image = assemblies[i] == NULL ? NULL : api->assembly_get_image(assemblies[i]);
        const char *actual = image == NULL ? NULL : api->image_get_name(image);
        if (actual != NULL && strcmp(actual, name) == 0) {
            if (match != NULL) return NULL;
            match = image;
        }
    }
    return match;
}

static bool YYGSignature(const YYGApi *api, const MethodInfo *method, const char *name, bool isStatic,
                         Il2CppClass *result, bool allowDerivedResult, uint32_t count, Il2CppClass *const parameters[]) {
    if (method == NULL || api->method_get_param_count(method) != count) return false;
    const char *actual = api->method_get_name(method);
    if (actual == NULL || strcmp(actual, name) != 0) return false;
    uint32_t implementation = 0;
    const uint32_t expectedFlags = isStatic ? 0x16u : 0x06u;
    if ((api->method_get_flags(method, &implementation) & 0x17u) != expectedFlags) return false;
    const Il2CppType *type = api->method_get_return_type(method);
    Il2CppClass *returnClass = type == NULL ? NULL : api->class_from_type(type);
    if (returnClass == NULL || (returnClass != result &&
        !(allowDerivedResult && api->class_is_assignable_from(result, returnClass)))) return false;
    for (uint32_t i = 0; i < count; i++) {
        const Il2CppType *param = api->method_get_param(method, i);
        if (param == NULL || api->class_from_type(param) != parameters[i]) return false;
    }
    return true;
}

static const MethodInfo *YYGFindMethod(const YYGApi *api, Il2CppClass *owner, const char *name, bool isStatic,
                                      Il2CppClass *result, bool allowDerivedResult,
                                      uint32_t count, Il2CppClass *const parameters[]) {
    const MethodInfo *match = NULL;
    const MethodInfo *method;
    void *iterator = NULL;
    while ((method = api->class_get_methods(owner, &iterator)) != NULL) {
        if (YYGSignature(api, method, name, isStatic, result, allowDerivedResult, count, parameters)) {
            if (match != NULL) return NULL;
            match = method;
        }
    }
    return match;
}

static Il2CppObject *YYGInvoke(const YYGApi *api, const MethodInfo *method, Il2CppObject *object, void **args) {
    Il2CppException *exception = NULL;
    Il2CppObject *result = api->runtime_invoke(method, object, args, &exception);
    return exception == NULL ? result : NULL;
}

typedef struct {
    Il2CppObject *root;
    const PropertyInfo *property;
    const MethodInfo *getter;
    const MethodInfo *instanceID;
    const Il2CppImage *system;
    Il2CppClass *rootClass;
    Il2CppClass *intClass;
} YYGEnergyAccess;

static YYGEnergyResult YYGResolveEnergyAccess(const YYGApi *api, YYGEnergyAccess *access) {
    if (api->thread_current() == NULL) return YYGEnergyContextUnavailable;
    const Il2CppDomain *domain = api->domain_get();
    if (domain == NULL) return YYGEnergyContextUnavailable;
    const Il2CppImage *game = YYGFindImage(api, domain, "Assembly-CSharp.dll");
    const Il2CppImage *unity = YYGFindImage(api, domain, "UnityEngine.CoreModule.dll");
    const Il2CppImage *system = api->get_corlib();
    if (game == NULL || unity == NULL || system == NULL) return YYGEnergyContextUnavailable;

    Il2CppClass *rootClass = api->class_from_name(game, "", "root");
    Il2CppClass *unityObject = api->class_from_name(unity, "UnityEngine", "Object");
    Il2CppClass *behaviour = api->class_from_name(unity, "UnityEngine", "Behaviour");
    Il2CppClass *sortClass = api->class_from_name(unity, "UnityEngine", "FindObjectsSortMode");
    Il2CppClass *typeClass = api->class_from_name(system, "System", "Type");
    Il2CppClass *arrayClass = api->class_from_name(system, "System", "Array");
    Il2CppClass *objectClass = api->class_from_name(system, "System", "Object");
    Il2CppClass *intClass = api->class_from_name(system, "System", "Int32");
    Il2CppClass *boolClass = api->class_from_name(system, "System", "Boolean");
    Il2CppClass *stringClass = api->class_from_name(system, "System", "String");
    if (rootClass == NULL || unityObject == NULL || behaviour == NULL || sortClass == NULL ||
        typeClass == NULL || arrayClass == NULL || objectClass == NULL || intClass == NULL ||
        boolClass == NULL || stringClass == NULL || !api->class_is_assignable_from(behaviour, rootClass)) {
        return YYGEnergySignatureMismatch;
    }

    const PropertyInfo *property = api->class_get_property_from_name(rootClass, "power");
    const MethodInfo *getter = property == NULL ? NULL : api->property_get_get_method(property);
    Il2CppClass *lookupParams[] = {typeClass, sortClass};
    Il2CppClass *indexParams[] = {intClass};
    const MethodInfo *find = YYGFindMethod(api, unityObject, "FindObjectsByType", true, arrayClass, true, 2, lookupParams);
    const MethodInfo *element = YYGFindMethod(api, arrayClass, "GetValue", false, objectClass, false, 1, indexParams);
    const MethodInfo *getName = YYGFindMethod(api, unityObject, "get_name", false, stringClass, false, 0, NULL);
    const MethodInfo *getActive = YYGFindMethod(api, behaviour, "get_isActiveAndEnabled", false, boolClass, false, 0, NULL);
    if (!YYGSignature(api, getter, "get_power", false, intClass, false, 0, NULL) ||
        find == NULL || element == NULL || getName == NULL || getActive == NULL) return YYGEnergySignatureMismatch;

    const Il2CppType *rootType = api->class_get_type(rootClass);
    Il2CppReflectionType *reflection = rootType == NULL ? NULL : api->type_get_object(rootType);
    if (reflection == NULL) return YYGEnergyInvocationFailed;
    int32_t unordered = 0; // UnityEngine.FindObjectsSortMode.None
    void *findArgs[] = {reflection, &unordered};
    Il2CppObject *found = YYGInvoke(api, find, NULL, findArgs);
    if (found == NULL) return YYGEnergyInvocationFailed;
    if (!api->class_is_assignable_from(arrayClass, api->object_get_class(found)) ||
        api->array_length((Il2CppArray *)found) != 1) return YYGEnergyNoUniqueRoot;

    int32_t first = 0;
    void *elementArgs[] = {&first};
    Il2CppObject *root = YYGInvoke(api, element, found, elementArgs);
    if (root == NULL || api->object_get_class(root) != rootClass) return YYGEnergyNoUniqueRoot;

    Il2CppObject *name = YYGInvoke(api, getName, root, NULL);
    Il2CppObject *active = YYGInvoke(api, getActive, root, NULL);
    if (name == NULL || active == NULL || api->object_get_class(name) != stringClass ||
        api->object_get_class(active) != boolClass) return YYGEnergyInvocationFailed;
    static const uint16_t canvas[] = {'C', 'a', 'n', 'v', 'a', 's'};
    const uint16_t *chars = api->string_chars((Il2CppString *)name);
    const bool *activeValue = api->object_unbox(active);
    if (chars == NULL || api->string_length((Il2CppString *)name) != 6 ||
        memcmp(chars, canvas, sizeof(canvas)) != 0 || activeValue == NULL || !*activeValue) return YYGEnergyNoUniqueRoot;

    const MethodInfo *instanceID = YYGFindMethod(api, unityObject, "GetInstanceID", false, intClass, false, 0, NULL);
    *access = (YYGEnergyAccess){root, property, getter, instanceID, system, rootClass, intClass};
    return YYGEnergyReadOK;
}

static bool YYGReadInt(const YYGApi *api, const YYGEnergyAccess *access, const MethodInfo *method, int32_t *value) {
    Il2CppObject *current = method == NULL ? NULL : YYGInvoke(api, method, access->root, NULL);
    if (current == NULL || api->object_get_class(current) != access->intClass) return false;
    const void *unboxed = api->object_unbox(current);
    if (unboxed == NULL) return false;
    memcpy(value, unboxed, sizeof(*value));
    return true;
}

static bool YYGReadObservation(const YYGApi *api, const YYGEnergyAccess *access, YYGEnergyObservation *observed) {
    *observed = (YYGEnergyObservation){0};
    if (!YYGReadInt(api, access, access->getter, &observed->value)) return false;
    YYGReadInt(api, access, access->instanceID, &observed->instanceID);
    return true;
}

static void *YYGOpenUnity(const char *frameworkPath) {
    return dlopen(frameworkPath, RTLD_NOLOAD | RTLD_FIRST | RTLD_LOCAL | RTLD_LAZY);
}

YYGEnergyResult YYGReadCurrentEnergy(const char *frameworkPath, YYGEnergyObservation *observed) {
    if (frameworkPath == NULL || observed == NULL || pthread_main_np() == 0) return YYGEnergyContextUnavailable;
    void *handle = YYGOpenUnity(frameworkPath);
    if (handle == NULL) return YYGEnergyRuntimeUnavailable;
    YYGApi api = {0};
    YYGEnergyAccess access = {0};
    YYGEnergyResult result = YYGResolve(handle, &api) ? YYGResolveEnergyAccess(&api, &access) : YYGEnergyRuntimeUnavailable;
    if (result == YYGEnergyReadOK && !YYGReadObservation(&api, &access, observed)) result = YYGEnergyInvocationFailed;
    dlclose(handle);
    return result;
}

// Only UIKit actions on the main thread can query or consume this process-local guard.
static bool YYGDidAttemptWrite;

bool YYGEnergyWriteAttempted(void) {
    return pthread_main_np() != 0 && YYGDidAttemptWrite;
}

static YYGEnergyResult YYGWriteOnAttachedMainThread(void *handle, const YYGApi *api, const YYGEnergyAccess *access,
                                                    YYGEnergyChange change, int32_t *readback, bool *hasReadback) {
    const MethodInfo *(*getSetter)(const PropertyInfo *) =
        (const MethodInfo *(*)(const PropertyInfo *))dlsym(handle, "il2cpp_property_get_set_method");
    Il2CppClass *(*getDeclaringType)(const MethodInfo *) =
        (Il2CppClass *(*)(const MethodInfo *))dlsym(handle, "il2cpp_method_get_declaring_type");
    const MethodInfo *setter = getSetter == NULL ? NULL : getSetter(access->property);
    Il2CppClass *voidClass = api->class_from_name(access->system, "System", "Void");
    Il2CppClass *parameters[] = {access->intClass};
    if (getDeclaringType == NULL || voidClass == NULL ||
        !YYGSignature(api, setter, "set_power", false, voidClass, false, 1, parameters) ||
        getDeclaringType(setter) != access->rootClass) return YYGEnergySetterUnavailable;

    YYGEnergyObservation observed;
    if (!YYGReadObservation(api, access, &observed) || !YYGEnergyChangeMatches(change, observed)) {
        return YYGEnergyWriteStale;
    }

    int32_t target = change.target;
    void *args[] = {&target};
    Il2CppException *exception = NULL;
    YYGDidAttemptWrite = true;
    api->runtime_invoke(setter, access->root, args, &exception);
    *hasReadback = YYGReadInt(api, access, access->getter, readback);
    if (exception != NULL) return YYGEnergySetterException;
    if (!*hasReadback) return YYGEnergyReadbackFailed;
    return *readback == change.target ? YYGEnergyReadOK : YYGEnergyReadbackMismatch;
}

YYGEnergyResult YYGIncreaseEnergyOnce(const char *frameworkPath, YYGEnergyChange change,
                                     int32_t *readback, bool *hasReadback) {
    if (frameworkPath == NULL || readback == NULL || hasReadback == NULL || pthread_main_np() == 0) {
        return YYGEnergyContextUnavailable;
    }
    *hasReadback = false;
    if (YYGDidAttemptWrite) return YYGEnergyWriteAlreadyAttempted;
    if (!YYGEnergyChangeMatches(change, change.before)) return YYGEnergyWriteStale;
    void *handle = YYGOpenUnity(frameworkPath);
    if (handle == NULL) return YYGEnergyRuntimeUnavailable;
    YYGApi api = {0};
    YYGEnergyAccess access = {0};
    YYGEnergyResult result = YYGResolve(handle, &api) ? YYGResolveEnergyAccess(&api, &access) : YYGEnergyRuntimeUnavailable;
    if (result == YYGEnergyReadOK) result = YYGWriteOnAttachedMainThread(handle, &api, &access, change, readback, hasReadback);
    dlclose(handle);
    return result;
}

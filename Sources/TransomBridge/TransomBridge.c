#include "TransomBridge.h"
#include <dlfcn.h>
#include <math.h>
#include <pthread.h>

// Independently written bridge. ABI reference links are in docs/SOURCES.md.
// Function existence does not guarantee compatibility with a new macOS version.
typedef AXError (*AXGetWindowFn)(AXUIElementRef, uint32_t *);
typedef int (*MainConnectionFn)(void);

static pthread_once_t once = PTHREAD_ONCE_INIT;
static void *skyLight;
static AXGetWindowFn getAXWindow;
static MainConnectionFn mainConnection;
static bool hasRelativeOrdering;

static void *loadSymbol(void *handle, const char *name) {
    void *symbol = dlsym(RTLD_DEFAULT, name);
    return symbol ? symbol : (handle ? dlsym(handle, name) : NULL);
}
static void initialize(void) {
    // System frameworks only; handles intentionally live for the process lifetime.
    void *ax = dlopen("/System/Library/Frameworks/ApplicationServices.framework/Frameworks/HIServices.framework/HIServices", RTLD_LAZY | RTLD_LOCAL);
    void *sky = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY | RTLD_LOCAL);
    skyLight = sky;
    getAXWindow = (AXGetWindowFn)loadSymbol(ax, "_AXUIElementGetWindow");
    mainConnection = (MainConnectionFn)loadSymbol(sky, "SLSMainConnectionID");
    // Preserve the legacy capability report. AppKit handles panel ordering.
    hasRelativeOrdering = mainConnection &&
        loadSymbol(sky, "SLSTransactionCreate") &&
        loadSymbol(sky, "SLSTransactionOrderWindow") &&
        loadSymbol(sky, "SLSTransactionCommit") &&
        loadSymbol(sky, "SLSGetWindowLevel") &&
        loadSymbol(sky, "SLSGetWindowSubLevel") &&
        loadSymbol(sky, "SLSTransactionSetWindowLevel") &&
        loadSymbol(sky, "SLSTransactionSetWindowSubLevel");
}
bool WBHasAXWindowID(void) {
    pthread_once(&once, initialize);
    return getAXWindow != NULL;
}

// ABI confirmed by the native drag trial. As with ordering, resolve it at runtime.
typedef int32_t (*DragRelativeFn)(int32_t, uint32_t, CGPoint);
static pthread_once_t dragOnce = PTHREAD_ONCE_INIT;
static DragRelativeFn dragRelative;

static void initializeDrag(void) {
    pthread_once(&once, initialize);
    dragRelative = (DragRelativeFn)loadSymbol(skyLight, "SLSDragWindowRelativeToMouse");
}

bool WBHasNativeDrag(void) {
    pthread_once(&dragOnce, initializeDrag);
    return mainConnection && dragRelative;
}

WBNativeDragButtons WBReadNativeDragButtons(void) {
    const CGEventSourceStateID session = kCGEventSourceStateCombinedSessionState;
    const uint32_t downs = CGEventSourceCounterForEventType(session, kCGEventLeftMouseDown);
    const uint32_t ups = CGEventSourceCounterForEventType(session, kCGEventLeftMouseUp);
    const bool held = CGEventSourceButtonState(session, kCGMouseButtonLeft);
    return (WBNativeDragButtons){
        .downs = downs,
        .ups = ups,
        .held = held && downs == CGEventSourceCounterForEventType(session, kCGEventLeftMouseDown) &&
                       ups == CGEventSourceCounterForEventType(session, kCGEventLeftMouseUp),
    };
}

WBNativeDragResult WBTryNativeDrag(uint32_t window, CGPoint offset, WBNativeDragButtons press,
                                  WBNativeDragAuthorize authorize, void *context) {
    if (!window || !press.held || !authorize || !isfinite(offset.x) || !isfinite(offset.y) || !WBHasNativeDrag()) {
        return WBNativeDragNotInvoked;
    }
    const int32_t connection = mainConnection();
    if (connection <= 0) return WBNativeDragNotInvoked;
    const WBNativeDragButtons current = WBReadNativeDragButtons();
    if (!current.held || current.downs != press.downs || current.ups != press.ups || !authorize(context)) {
        return WBNativeDragNotInvoked;
    }
    // A failure code does not tell us whether this press was consumed.
    return dragRelative(connection, window, offset) == 0 ? WBNativeDragAccepted : WBNativeDragInvoked;
}
AXError WBCopyAXWindowID(AXUIElementRef element, uint32_t *windowID) {
    pthread_once(&once, initialize);
    if (!element || !windowID) return kAXErrorIllegalArgument;
    *windowID = 0;
    return getAXWindow ? getAXWindow(element, windowID) : kAXErrorNotImplemented;
}
bool WBHasRelativeOrdering(void) {
    pthread_once(&once, initialize);
    return hasRelativeOrdering;
}
CFArrayRef WBCopyOnScreenWindowIDs(void) {
    return CGWindowListCreate(kCGWindowListOptionOnScreenOnly | kCGWindowListExcludeDesktopElements, kCGNullWindowID);
}

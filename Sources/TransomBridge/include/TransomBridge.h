#ifndef TRANSOM_BRIDGE_H
#define TRANSOM_BRIDGE_H
#include <ApplicationServices/ApplicationServices.h>
#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif
/// All private entry points are optional, resolved at runtime. No injection/SIP changes.
bool WBHasAXWindowID(void);
AXError WBCopyAXWindowID(AXUIElementRef element, uint32_t *windowID);
bool WBHasRelativeOrdering(void);
/// Runtime symbol availability only. Does not query permissions or mouse state.
bool WBHasNativeDrag(void);
typedef struct {
    uint32_t downs;
    uint32_t ups;
    bool held;
} WBNativeDragButtons;
WBNativeDragButtons WBReadNativeDragButtons(void);
typedef enum {
    WBNativeDragNotInvoked,
    WBNativeDragInvoked,
    WBNativeDragAccepted,
} WBNativeDragResult;
typedef bool (*WBNativeDragAuthorize)(void *context);
/// Consume the caller's permit after checking the connection and button session.
WBNativeDragResult WBTryNativeDrag(uint32_t window, CGPoint offset, WBNativeDragButtons press,
                                  WBNativeDragAuthorize authorize, void *context);
/// Public CoreGraphics API that Swift cannot call directly (CGWindowListCreate): the IDs of the on-screen
/// windows, front to back, desktop elements excluded. The caller owns the returned array.
CFArrayRef WBCopyOnScreenWindowIDs(void);
#ifdef __cplusplus
}
#endif
#endif

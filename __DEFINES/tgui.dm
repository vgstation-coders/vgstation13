/// Green eye; fully interactive
#define UI_INTERACTIVE 2
/// Orange eye; updates but is not interactive
#define UI_UPDATE 1
/// Red eye; disabled, does not update
#define UI_DISABLED 0
/// UI Should close
#define UI_CLOSE -1

/// Maximum number of windows that can be suspended/reused
/// Normally 5.
/// There's an issue that causes the cursor to always show the loading animation
/// if tgui windows are open (pooled hidden windows count as well).
#define TGUI_WINDOW_SOFT_LIMIT 0

/// Maximum number of open windows
#define TGUI_WINDOW_HARD_LIMIT 9

/// How long an already loaded (ready) pooled window gets to answer the open ping
/// before it is treated as a zombie window and closed
#define TGUI_PING_TIMEOUT 4 SECONDS

/// How long a new window gets to load and send ready before we close it
#define TGUI_WINDOW_STARTUP_TIMEOUT (60 SECONDS)

/// Used for rate-limiting to prevent DoS by excessively refreshing a TGUI window
#define TGUI_REFRESH_FULL_UPDATE_COOLDOWN (1 SECONDS)

/// Window does not exist
#define TGUI_WINDOW_CLOSED 0
/// Window was just opened, but is still not ready to be sent data
#define TGUI_WINDOW_LOADING 1
/// Window is free and ready to receive data
#define TGUI_WINDOW_READY 2

// Though not the maximum renderable ByondUis within tgui, this is the maximum that the server will manage per-UI
#define TGUI_MANAGED_BYONDUI_LIMIT 10

// These are defines instead of being inline, as they're being sent over
// from tgui-core, so can't be easily played with
#define TGUI_MANAGED_BYONDUI_TYPE_RENDER "renderByondUi"
#define TGUI_MANAGED_BYONDUI_TYPE_UNMOUNT "unmountByondUi"

#define TGUI_MANAGED_BYONDUI_PAYLOAD_ID "renderByondUi"

/// Get a window id based on the provided pool index
#define TGUI_WINDOW_ID(index) "tgui-window-[index]"
/// Get a pool index of the provided window id
#define TGUI_WINDOW_INDEX(window_id) text2num(copytext(window_id, 13))

/// Creates a message packet for sending via output()
// This is {"type":type,"payload":payload}, but pre-encoded. This is much faster
// than doing it the normal way.
// To ensure this is correct, this is unit tested in tgui_create_message.
#define TGUI_CREATE_MESSAGE(type, payload) ( \
	"%7b%22type%22%3a%22[type]%22%2c%22payload%22%3a[url_encode(json_encode(payload))]%7d" \
)

/**
 * NAMEOF: Compile time checked variable name to string conversion
 * evaluates to a string equal to "X", but compile errors if X isn't a var on datum.
 **/
#define NAMEOF(datum, X) (#X || ##datum.##X)

/// Call by name proc reference, checks if the proc exists on either the given type or as a global proc
#define TYPE_PROC_REF(TYPE, X) (nameof(##TYPE.proc/##X))

// The pre-rendered tracker map PNGs in data/minimaps/: MAX_ICON_DIMENSION pixels
// square at ICON_SIZE pixels per tile, so they cover MAX_ICON_DIMENSION / ICON_SIZE
// tiles per side whatever the size of the world.
#define MAX_ICON_DIMENSION 2000
#define ICON_SIZE 4

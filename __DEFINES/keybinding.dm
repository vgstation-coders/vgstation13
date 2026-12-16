// Keybinding categories, used to group binds in the preferences menu.
#define CATEGORY_CLIENT "CLIENT"
#define CATEGORY_COMMUNICATION "COMMUNICATION"
#define CATEGORY_ADMIN "ADMIN"
#define CATEGORY_MOVEMENT "MOVEMENT"
#define CATEGORY_MOB "MOB"
#define CATEGORY_CARBON "CARBON"
#define CATEGORY_TARGETING "TARGETING"
#define CATEGORY_ROBOT "ROBOT"
#define CATEGORY_MISC "MISC"

// Lower weights run first when several binds share a key.
#define WEIGHT_HIGHEST 0
#define WEIGHT_ADMIN 10
#define WEIGHT_CLIENT 20
#define WEIGHT_ROBOT 30
#define WEIGHT_MOB 40
#define WEIGHT_LIVING 50
#define WEIGHT_LOWEST 999

/// A key in a keybinding's default list that means "nothing bound by default".
#define UNBOUND_KEY "Unbound"

/// Most keys a client can hold at once before the oldest one is released.
#define HELD_KEY_BUFFER_LENGTH 15
/// Most keybindings one keypress may fire.
#define MAX_COMMANDS_PER_KEY 5
/// Keypresses per second past which a client is kicked (twice in a row, to allow for lag spikes).
#define MAX_KEYPRESS_AUTOKICK 50
/// Longest key name BYOND sends; anything longer is forged.
#define MAX_KEYPRESS_COMMANDLENGTH 16
/// Most keys one keybinding may have.
#define MAX_KEYS_PER_KEYBIND 5

// The two macro sets in interface/skin.dmf. Tab switches between them.
#define MACRO_SET_CLASSIC "macro"
#define MACRO_SET_HOTKEY "hotkeymode"

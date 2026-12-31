#define MACHINE_POWER_USE_NONE   0
#define MACHINE_POWER_USE_IDLE   1
#define MACHINE_POWER_USE_ACTIVE 2

// AI (i.e. game AI, not the AI player) controlled bots
#define BOT_PATROL 1
#define BOT_BEACON 2
#define BOT_CONTROL 4
#define BOT_DENSE 8
#define BOT_NOT_CHASING 16
#define BOT_SPACEWORTHY 32

// /obj/machinery/space_heater.nocell values
#define SPACE_HEATER_NOCELL_NONE 0
#define SPACE_HEATER_NOCELL_CAMPFIRE 1
#define SPACE_HEATER_NOCELL_STOVE 2

// Vending machine product categories, see /datum/data/vending_product
#define VEND_CAT_NORMAL		1
#define VEND_CAT_HIDDEN		2	// contraband, shown when the machine is hacked
#define VEND_CAT_COIN		3	// premium, shown when a coin is inserted
#define VEND_CAT_VOUCH		4	// only given by vouchers
#define VEND_CAT_HOLIDAY	5

// How a mob may buy from a vending machine, see /obj/machinery/vending/proc/get_vend_mode()
#define VEND_REFUSED	0
#define VEND_PAID		1
#define VEND_FREE		2

// What /obj/machinery/vending/proc/request_vend() did
#define VEND_RESULT_DENIED	"denied"
#define VEND_RESULT_NONE	"none"
#define VEND_RESULT_VENDED	"vended"
#define VEND_RESULT_PENDING	"pending"

// Shuttle-to-shuttle docking. See code/datums/docking.dm.

// /datum/shuttle/proc/request_docking() results
#define SDR_OK_PENDING             0 // Request sent, waiting for the target's answer
#define SDR_OK_ACCEPTED            1 // Accepted at once (forced, or the target auto-accepts) and the approach has started
#define SDR_ERR_SELF               2
#define SDR_ERR_BUSY               3 // One of the shuttles already has a request waiting for an answer
#define SDR_ERR_TRANSIT            4
#define SDR_ERR_BAD_LOCATION       5
#define SDR_ERR_NO_COMPATIBLE_PORT 6
#define SDR_ERR_NO_ROOM            7 // Compatible ports exist, but the requester's hull won't fit alongside the target
#define SDR_ERR_PROHIBITED         8
#define SDR_ERR_CANT_MOVE          9 // The requester is locked down or its engines are cooling down
#define SDR_ERR_FAILED             10 // The approach couldn't be started
#define SDR_ERR_OUT_OF_RANGE       11 // The ships aren't both stopped within SHIP_DOCK_RANGE of each other on the overmap
#define SDR_ERR_CANT_MEET          12 // One of the ships can't stop in deep space, so it can't fly to a rendezvous point

// /datum/shuttle_dock_request states
#define SDR_STATE_PENDING 1 // Waiting for the target's answer
#define SDR_STATE_INBOUND 2 // Accepted, the initiator is on its way
#define SDR_STATE_DOCKED  3 // The initiator is docked alongside the target
#define SDR_STATE_ENDED   4
#define SDR_STATE_MEETING 5 // A rendezvous was agreed: both ships fly to the point, then the initiator docks without asking again

#define SHUTTLE_DOCKING_PROHIBITED 0 // Requests are refused both ways, and the shuttle is never listed as a docking target
#define SHUTTLE_DOCKING_HIDDEN     1 // Requests work, but the shuttle isn't listed as a target on shuttle consoles
#define SHUTTLE_DOCKING_VISIBLE    2 // Requests work, and the shuttle is listed as a target on shuttle consoles

// What a shuttle does with one docked to it on a flight, see /datum/shuttle/proc/docking_link_policy()
#define DOCK_LINK_CARRY              1 // It comes along
#define DOCK_LINK_RELEASE            2 // It's let go before the shuttle leaves
#define DOCK_LINK_RELEASE_ON_ARRIVAL 3 // It comes along through hyperspace, and is let go in deep space before the shuttle lands
#define DOCK_LINK_BLOCK              4 // No course can be set while it's docked

#define SDR_REQUEST_TIMEOUT (60 SECONDS)

#define SDR_DEBUG_PORT_SELECTION FALSE // TRUE sends port selection traces from /datum/shuttle/proc/find_dock_pair() to admins. Useful when mapping dynamic ports on a new shuttle.

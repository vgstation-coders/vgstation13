#define SOFT_DM "digital messenger"
#define SOFT_CM "crew manifest"
#define SOFT_FL "flashlight"
#define SOFT_RT "redundant threading"
#define SOFT_VE "volume enhancer"
#define SOFT_RS "remote signaller"
#define SOFT_NW "newscaster"
#define SOFT_WJ "wirejack"
#define SOFT_CS "chem synth"
#define SOFT_FS "food synth"
#define SOFT_UT "universal translator"
#define SOFT_MS "medical supplement"
#define SOFT_SS "security supplement"
#define SOFT_AS "atmosphere sensor"
#define SOFT_PS "pai positioning system"
#define SOFT_XS "pai expedition tracker"
#define SOFT_HM "holomap viewer"
#define SOFT_ME "meson augmentation"
#define SOFT_MECH "exosuit control"
#define SOFT_UN "uninstall"
#define SOFT_BY	"buy"

#define SOFT_SS_HUD "securityhud"
#define SOFT_MM_HUD "medicalhud"

// pAI wirejack. The range is measured between the pAI's turf and the target's turf, which is the
// holder's or the host's tile because the pAI reports its outermost turf.
#define WIREJACK_RANGE 1
#define WIREJACK_TICK (1 SECONDS)
#define WIREJACK_STEP_MIN 10 // % per tick
#define WIREJACK_STEP_MAX 20
#define WIREJACK_COMPLETE 100

// A wirejacked camera keeps feeding the pAI only while the card stays inside the room the camera
// watches. The station cameras view_range is 7, so this is the camera's own field of view: the
// holder can move about the room, but not wander off with the feed.
#define WIREJACK_CAMERA_RANGE 7

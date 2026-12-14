// Subsystem defines.
// All in one file so it's easier to see what everything is relative to.

#define SS_INIT_TICKER_SPAWN       999
#define SS_INIT_DBCORE			   900
#define SS_INIT_SSdbcore	       800
#define SS_INIT_RUST               26
#define SS_INIT_PLANT              25.5
#define SS_INIT_SUPPLY_SHUTTLE     25
#define SS_INIT_SUN                24
#define SS_INIT_GARBAGE            23
#define SS_INIT_JOB                22
#define SS_INIT_HUMANS             21
#define SS_INIT_MAP                20
#define SS_INIT_ATOMS              19.75 // Initializes all atoms. Must run after the map is loaded (SS_INIT_MAP) and before anything that expects atoms to be initialized.
#define SS_INIT_COMPONENT          19.5
#define SS_INIT_POWER              19
#define SS_INIT_PERSISTENCE_MISC   18.5 // Because Tetris needs to read from previous rounds. It inits in 0 seconds anyway.
#define SS_INIT_OBJECT             18
#define SS_INIT_PIPENET            17.5
#define SS_INIT_XENOARCH           17
#define SS_INIT_MORE_INIT          16
#define SS_INIT_AIR                15
#define SS_INIT_LIGHTING           14
#define SS_INIT_UNSPECIFIED        0
#define SS_INIT_EMERGENCY_SHUTTLE -19
#define SS_INIT_ASSETS            -20
#define SS_INIT_TICKER            -21
#define SS_INIT_FINISH            -22
#define SS_INIT_OVERMAP           -23
#define SS_INIT_PERSISTENCE_MAP	  -98
#define SS_INIT_PATHFINDER        -100
#define SS_INIT_DAYNIGHT		  -200

//! ## Atom initialization

/// SSatoms hasn't initialized yet; New() should not call initialize(mapload). Atoms created before
/// the subsystem runs (map load, world turf generation, etc.) are initialized by SSatoms itself.
#define INITIALIZATION_INSSATOMS 0
/// New() should call initialize(TRUE)
#define INITIALIZATION_INNEW_MAPLOAD 2
/// New() should call initialize(FALSE)
#define INITIALIZATION_INNEW_REGULAR 1

/// The type and its subtypes initialize in New(), even during a map load, instead of waiting for the rest of the load.
/// For atoms that other code looks up before the load's atoms initialize, such as landmarks.
#define INITIALIZE_IMMEDIATE(X) ##X/New(loc, ...){\
	..();\
	if(!initialized && SSatoms) {\
		var/previous_initialized_value = SSatoms.initialized;\
		SSatoms.initialized = INITIALIZATION_INNEW_MAPLOAD;\
		args[1] = TRUE;\
		SSatoms.InitAtom(src, FALSE, args);\
		SSatoms.initialized = previous_initialized_value;\
	}\
}

//! ### initialize() hints (return values)

/// Nothing happens
#define INITIALIZE_HINT_NORMAL 0
/// Call LateInitialize() at the end of all atom initialization (only for maploaded atoms)
#define INITIALIZE_HINT_LATELOAD 1
/// qdel the atom after initialization
#define INITIALIZE_HINT_QDEL 2

//! ### Bad initialize() call reasons (bitflags, stored in SSatoms.BadInitializeCalls)

/// Didn't call the parent initialize(mapload)
#define BAD_INIT_DIDNT_INIT 1
/// Didn't return an initialize hint
#define BAD_INIT_NO_HINT 2
/// qdel'd before initialize() ran
#define BAD_INIT_QDEL_BEFORE 4
/// Slept during initialize()
#define BAD_INIT_SLEPT 8

#define SS_PRIORITY_TIMER          1000
#define FIRE_PRIORITY_RUNECHAT	   410
#define SS_PRIORITY_WEATHER        210
#define SS_PRIORITY_TICKER         200
#define SS_PRIORITY_MOB            150
#define SS_PRIORITY_PATHING        149
#define SS_PRIORITY_BOTS           145
#define SS_PRIORITY_COMPONENT      125
#define SS_PRIORITY_NANOUI         120
#define SS_PRIORITY_TGUI           115
#define SS_PRIORITY_VOTE           110
#define SS_PRIORITY_FAST_OBJECTS   105
#define SS_PRIORITY_OBJECTS        100
#define SS_PRIORITY_POWER          95
#define SS_PRIORITY_MACHINERY      90
#define SS_PRIORITY_ENGINES		   89
#define SS_PRIORITY_PIPENET        85
#define SS_PRIORITY_AIR            70
#define SS_PRIORITY_MAPPING		   67
#define SS_PRIORITY_OVERMAP		   66
#define SS_PRIORITY_EVENT          65
#define SS_PRIORITY_DISEASE        60
#define SS_PRIORITY_FAST_MACHINERY 55
#define SS_PRIORITY_PLANT          40
#define SS_PRIORITY_UNSPECIFIED    30
#define SS_PRIORITY_SOUNDS		   23
#define SS_PRIORITY_THERM_ENTROPY_RECHECK  22
#define SS_PRIORITY_THERM_ENTROPY  21
#define SS_PRIORITY_LIGHTING       20
#define SS_PRIORITY_THERM_DISS     19
#define SS_PRIORITY_AMBIENCE	   18
#define SS_PRIORITY_DBCORE		   17
#define SS_PRIORITY_MUSIC          16
#define SS_PRIORITY_SUN            3
#define SS_PRIORITY_GARBAGE        2
#define SS_PRIORITY_INACTIVITY     1
#define SS_PRIORITY_BURNABLE	  -50
#define SS_PRIORITY_DAYNIGHT	  -200
#define SS_PRIORITY_NEWS          -1000

#define SS_WAIT_WEATHER         	2 SECONDS
#define SS_WAIT_MACHINERY           2 SECONDS //TODO move the rest of these to defines
#define SS_WAIT_BOTS           		1 SECONDS
#define SS_WAIT_FAST_MACHINERY      0.7 SECONDS
#define SS_WAIT_FAST_OBJECTS        0.5 SECONDS
#define SS_WAIT_THERM_ENTROPY     	2 SECONDS
#define SS_WAIT_THERM_ENTROPY_RECHECK	60 SECONDS
#define SS_WAIT_THERM_DISS			1 SECONDS
#define SS_WAIT_TICKER              2 SECONDS
#define SS_WAIT_ENGINES				30 SECONDS
#define SS_WAIT_BURNABLE			3 SECONDS

#define SS_DISPLAY_TIMER          -110
#define SS_DISPLAY_GARBAGE        -100
#define SS_DISPLAY_AIR            -90
#define SS_DISPLAY_LIGHTING       -80
#define SS_DISPLAY_MOB            -70
#define SS_DISPLAY_COMPONENT      -69
#define SS_DISPLAY_FAST_OBJECTS   -65
#define SS_DISPLAY_OBJECTS        -60
#define SS_DISPLAY_MACHINERY      -50
#define SS_DISPLAY_BOTS           -45
#define SS_DISPLAY_PIPENET        -40
#define SS_DISPLAY_FAST_MACHINERY -30
#define SS_DISPLAY_PLANT          -25
#define SS_DISPLAY_POWER          -20
#define SS_DISPLAY_TICKER         -10
#define SS_DISPLAY_UNSPECIFIED     0
#define SS_DISPLAY_WEATHER         5
#define SS_DISPLAY_ENGINES		   6
#define SS_DISPLAY_SUN             10
#define SS_DISPLAY_THERM_ENTROPY_RECHECK   12
#define SS_DISPLAY_THERM_ENTROPY   13
#define SS_DISPLAY_THERM_DISS      14
#define SS_DISPLAY_DBCORE		   15
#define SS_DISPLAY_DAYNIGHT		   20
#define SS_DISPLAY_BURNABLE		   21

#define SS_TRASH                  "trash"
#define SS_CLEANABLE              "cleanable_decals"
#define SS_BLOOD                  "blood"
#define SS_GIBS                   "gibs"
#define SS_TRACKS                 "tracks"

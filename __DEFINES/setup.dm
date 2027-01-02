//This file was auto-corrected by findeclaration.exe on 25.5.2012 20:42:31
#ifndef SPACEMAN_DMM
#define MIN_COMPILER_VERSION 515
#if DM_VERSION < MIN_COMPILER_VERSION
#error Your version of byond is too old, you need version 516 or higher
#endif
#endif
#define RUNWARNING // disable if they re-enable run() in 507 or newer.
                   // They did, tested in 508.1296 - N3X

// Defines for the shuttle
#define SHUTTLE_ON_STANDBY 0
#define SHUTTLE_ON_STATION 1
#define SHUTTLE_ON_CENTCOM 2

#ifndef RUNWARNING
#warn If you have issues with retrieving logs update byond on the server and client to 507.1277 or greater, or uncomment RUNWARNING
#endif

#define DEBUG
#define PROFILE_MACHINES // Disable when not debugging.

#define ARBITRARILY_LARGE_NUMBER 10000 //Used in delays.dm and vehicle.dm. Upper limit on delays
#define ARBITRARILY_PLANCK_NUMBER 1.417*(10**32) //1.417×10^32. Because ARBITRARILY_LARGE_NUMBER is too small and INF is too large
#define MAX_VALUE 65535

#ifdef PROFILE_MACHINES
#define CHECK_DISABLED(TYPE) if(disable_##TYPE) return
var/global/disable_scrubbers = 0
var/global/disable_vents     = 0
#else
#define CHECK_DISABLED(TYPE) /* DO NOTHINK */
#endif

#define PIPING_LAYER(base, piping_layer) base + ((piping_layer - PIPING_LAYER_DEFAULT) * PIPING_LAYER_LCHANGE)

#define PIPING_LAYER_DEFAULT	3 //starting value - this is the "central" pipe
#define PIPING_LAYER_INCREMENT	1 //how much the smallest step in piping_layer is

#define PIPING_LAYER_MIN	1
#define PIPING_LAYER_MAX	5

#define PIPING_LAYER_P_X		5*PIXEL_MULTIPLIER //each positive increment of piping_layer changes the pixel_x by this amount
#define PIPING_LAYER_P_Y		-5*PIXEL_MULTIPLIER //same, but negative because they form a diagonal
#define PIPING_LAYER_LCHANGE	0.05 //how much the layer var changes per increment

#define mouse_respawn_time 5 //Amount of time that must pass between a player dying as a mouse and repawning as a mouse. In minutes.

#define DEFAULT_LOBBY_TIME 5 MINUTES

// Pressure limits.
#define HAZARD_HIGH_PRESSURE 550	//This determins at what pressure the ultra-high pressure red icon is displayed. (This one is set as a constant)
#define WARNING_HIGH_PRESSURE 325 	//This determins when the orange pressure icon is displayed (it is 0.7 * HAZARD_HIGH_PRESSURE)
#define WARNING_LOW_PRESSURE 50 	//This is when the gray low pressure icon is displayed. (it is 2.5 * HAZARD_LOW_PRESSURE)
#define HAZARD_LOW_PRESSURE 20		//This is when the black ultra-low pressure icon is displayed. (This one is set as a constant)

#define TEMPERATURE_DAMAGE_COEFFICIENT 1.5	//This is used in handle_temperature_damage() for humans, and in reagents that affect body temperature. Temperature damage is multiplied by this amount.
#define SPLASH_SCALD_DAMAGE_COEFFICIENT (2/3) //Reagent scalding damage via splashing is multiplied by this.
#define BODYTEMP_DEFAULT 310.055 //98.7 F
#define BODYTEMP_AUTORECOVERY_DIVISOR 0.5 //This is the divisor which handles how much of the temperature difference between the current body temperature and 310.15K (optimal temperature) humans auto-regenerate each tick. The higher the number, the slower the recovery. This is applied each tick, so long as the mob is alive.
#define BODYTEMP_AUTORECOVERY_MAXIMUM 2.0 //Maximum amount of kelvin moved toward 310.15K per tick. So long as abs(310.15 - bodytemp) is more than 0.5 .

#define BODYTEMP_COLD_DIVISOR 200 //Similar to the BODYTEMP_AUTORECOVERY_DIVISOR, but this is the divisor which is applied at the stage that follows autorecovery. This is the divisor which comes into play when the human's loc temperature is lower than their body temperature. Make it lower to lose bodytemp faster.

#define PRESSUREFACTOR_NO_LINEAR 1.5  // Where growth of the pressure factor stops being linear
#define COLD_PRESSUREFACTOR_MAX (PRESSUREFACTOR_NO_LINEAR)/((-1/PRESSUREFACTOR_NO_LINEAR)+1)    // The highest that heat loss can be multiplied by due to pressure. Depends on where non linear starts.

#define BODYTEMP_HEAT_DIVISOR 80 //Similar to the BODYTEMP_AUTORECOVERY_DIVISOR, but this is the divisor which is applied at the stage that follows autorecovery. This is the divisor which comes into play when the human's loc temperature is higher than their body temperature. Make it lower to gain bodytemp faster.
#define BODYTEMP_HEATING_MAX 10 //The maximum number of degrees that your body can heat up in 1 tick, when in a hot area.

#define BODYTEMP_HEAT_DAMAGE_LIMIT 360.15 // The limit the human body can take before it starts taking damage from heat.
#define BODYTEMP_COLD_DAMAGE_LIMIT 220.15 // The limit the human body can take before it starts taking damage from coldness.

#define SPACE_SUIT_MAX_HEAT_PROTECTION_TEMPERATURE 5000	//These need better heat protect
#define FIRESUIT_MAX_HEAT_PROTECTION_TEMPERATURE 30000 //what max_heat_protection_temperature is set to for firesuit quality headwear. MUST NOT BE 0.
#define FIRE_HELMET_MAX_HEAT_PROTECTION_TEMPERATURE 30000 //for fire helmet quality items (red and white hardhats)

#define HELMET_MAX_HEAT_PROTECTION_TEMPERATURE 600	//For normal helmets

#define ARMOR_MAX_HEAT_PROTECTION_TEMPERATURE 600	//For armor

#define GLOVES_MAX_HEAT_PROTECTION_TEMPERATURE 1500		//For some gloves
#define SHOE_MAX_HEAT_PROTECTION_TEMPERATURE 1500		//For gloves

#define IS_SPACE_COLD 1
#define PRESSURE_DAMAGE_COEFFICIENT 4 //The amount of pressure damage someone takes is equal to (pressure / HAZARD_HIGH_PRESSURE)*PRESSURE_DAMAGE_COEFFICIENT, with the maximum of MAX_PRESSURE_DAMAGE
#define MAX_HIGH_PRESSURE_DAMAGE 4	//This used to be 20... I got this much random rage for some retarded decision by polymorph?! Polymorph now lies in a pool of blood with a katana jammed in his spleen. ~Errorage --PS: The katana did less than 20 damage to him :(
#define LOW_PRESSURE_DAMAGE 2 	//The amounb of damage someone takes when in a low pressure area (The pressure threshold is so low that it doesn't make sense to do any calculations, so it just applies this flat value).

#define PRESSURE_SUIT_REDUCTION_COEFFICIENT 0.8 //This is how much (percentual) a suit with the flag STOPSPRESSUREDMG reduces pressure.
#define PRESSURE_HEAD_REDUCTION_COEFFICIENT 0.4 //This is how much (percentual) a helmet/hat with the flag STOPSPRESSUREDMG reduces pressure.

// Heat Conductivity - 1 is fully conductive, 0 is fully insulative.
#define ARMOUR_HEAT_CONDUCTIVITY		0.4	//For armour
#define INS_ARMOUR_HEAT_CONDUCTIVITY 	0.2	//For heat insulated suits like hardsuits or jumpers.

#define MASK_HEAT_CONDUCTIVITY			0.4	//For normal masks
#define INS_MASK_HEAT_CONDUCTIVITY 		0.2	//For heat insulated masks such as a balaclavas, scarves & gas masks

#define JUMPSUIT_HEAT_CONDUCTIVITY		0.4 //For normal jumpsuits
#define INS_JUMPSUIT_HEAT_CONDUCTIVITY	0.1 //For heat insulated jumpsuits, if such a thing is even possible.

#define SHOE_HEAT_CONDUCTIVITY			0.4	//For normal shoes.
#define INS_SHOE_HEAT_CONDUCTIVITY		0.3	//For insulated shoes like jackboots or magboots.

#define HELMET_HEAT_CONDUCTIVITY		0.4 //For helmets
#define INS_HELMET_HEAT_CONDUCTIVITY	0.2 //For heat insulated helmets

#define GLOVES_HEAT_CONDUCTIVITY		0.4	//For normal gloves.
#define INS_GLOVES_HEAT_CONDUCTIVITY	0.2	//For some heat insulated gloves (black and yellow.)

#define SNOWGEAR_HEAT_CONDUCTIVITY 		0.2	// for now
#define SPACESUIT_HEAT_CONDUCTIVITY		0	// until a time where space is no longer cold

// Doors!
#define DOOR_CRUSH_DAMAGE 10

// Factor of how fast mob nutrition decreases
#define HUNGER_FACTOR 0.15  // Please remember when editing this that it will also affect hypothermia.

#define FIRE_SPREAD_RADIOSITY_SCALE		0.85
#define FIRE_CARBON_ENERGY_RELEASED	  500000 //Amount of heat released per mole of burnt carbon into the tile
#define FIRE_PLASMA_ENERGY_RELEASED	 3000000 //Amount of heat released per mole of burnt plasma into the tile
#define FIRE_GROWTH_RATE			40000 //For small fires

//#define WATER_BOIL_TEMP 393

var/turf/space/Space_Tile = locate(/turf/space) // A space tile to reference when atmos wants to remove excess heat.

//This was a define, but I changed it to a variable so it can be changed in-game.(kept the all-caps definition because... code...) -Errorage
var/MAX_EXPLOSION_RANGE = 32

#define HUMAN_STRIP_DELAY 40 //takes 40ds = 4s to strip someone.
#define HUMAN_REVERSESTRIP_DELAY 20
#define MONKEY_STRIP_DELAY 40
#define MONKEY_REVERSESTRIP_DELAY 5

#define ALIEN_SELECT_AFK_BUFFER 1 // How many minutes that a person can be AFK before not being allowed to be an alien.
#define ROLE_SELECT_AFK_BUFFER  1 // Default value.

#define DATAHUD_RANGE_OVERHEAD	7	//how many tiles away from the edge of the client's view do the HUD icons start appearing
									//necessary due to them only being updated on Life()

#define ADMINBUS_MAX_CAPACITY	16

//WEIGHT CLASSES
#define W_CLASS_TINY 	1
#define W_CLASS_SMALL 	2
#define W_CLASS_MEDIUM 	3
#define W_CLASS_LARGE 	4
#define W_CLASS_HUGE 	5
#define W_CLASS_GIANT 	20


//ITEM INVENTORY SLOT BITMASKS
#define SLOT_OCLOTHING 	(1)
#define SLOT_ICLOTHING 	(1<<1)
#define SLOT_GLOVES 	(1<<2)
#define SLOT_EYES 		(1<<3)
#define SLOT_EARS 		(1<<4)
#define SLOT_MASK 		(1<<5)
#define SLOT_HEAD 		(1<<6)
#define SLOT_FEET 		(1<<7)
#define SLOT_ID 		(1<<8)
#define SLOT_BELT 		(1<<9)
#define SLOT_BACK 		(1<<10)
#define SLOT_POCKET 	(1<<11)		//this is to allow items with a w_class of 3 or 4 to fit in pockets.
#define SLOT_DENYPOCKET (1<<12)	//this is to deny items with a w_class of 2 or 1 to fit in pockets.
#define SLOT_TWOEARS 	(1<<13)
#define SLOT_LEGS 		(1<<14)


//MANNEQUIN SLOT BITMASKS
#define SLOT_MANNEQUIN_ICLOTHING	"uniform"
#define SLOT_MANNEQUIN_FEET			"shoes"
#define SLOT_MANNEQUIN_GLOVES		"gloves"
#define SLOT_MANNEQUIN_EARS			"earset"
#define SLOT_MANNEQUIN_OCLOTHING	"suit"
#define SLOT_MANNEQUIN_EYES			"glasses"
#define SLOT_MANNEQUIN_BELT			"belt"
#define SLOT_MANNEQUIN_MASK			"mask"
#define SLOT_MANNEQUIN_HEAD			"hat"
#define SLOT_MANNEQUIN_BACK			"backpack"
#define SLOT_MANNEQUIN_ID			"idcard"


//FLAGS BITMASK

#define NONE 					0

//Item flags!
#define PROXMOVE				(1) // Will the code check us when we move or when something moves near us? Note that if the item doesn't have this flag, HasProximity() will never execute for it.
#define FPRINT					(1<<1) // takes a fingerprint
#define INVULNERABLE 			(1<<2)
#define HEAR					(1<<3) // This flag is necessary to give an item (or mob) the ability to hear spoken messages! Mobs without a client still won't hear anything unless given HEAR_ALWAYS
#define HEAR_ALWAYS 			(1<<4) // Assign a virtualhearer to the mob even when no client is controlling it. (technically not an item flag, but related to the above)
#define TWOHANDABLE				(1<<5)
#define MUSTTWOHAND				(1<<6)
#define SLOWDOWN_WHEN_CARRIED 	(1<<7) //Apply slowdown when carried in hands, instead of only when worn
#define NOBLOODY				(1<<8) // used to items if they don't want to get a blood overlay
#define NO_ATTACK_MSG			(1<<9) // when an item has this it produces no "X has been hit by Y with Z" message with the default handler
#define NO_THROW_MSG 			(1<<10) // produce no "X has thrown Y" message when somebody throws this item
#define NO_STORAGE_MSG 			(1<<11) // produce no "X puts the Y into the backpack" message when somebody moves this item in their inventory
#define OPENCONTAINER			(1<<12) // is an open container for chemistry purposes
#define	NOREACT 				(1<<13) // Reagents don't react inside this container.
#define TIMELESS				(1<<14) // Immune to time manipulation.
#define SILENTCONTAINER			(1<<15) //reactions inside make no noise
#define ATOM_INITIALIZED 		(1<<16) // initialize() was called
//define <>						(1<<17)
//define <>						(1<<18)
//define <>						(1<<19)
//define <>				 		(1<<20)
//define <>						(1<<21)
//define <>						(1<<22)
//define <>						(1<<23) <- Don't go higher! As of 2025 we are limited to 24 bits for bitwise operations.

#define ALL 					(~0)

//These go in flow_flags but don't really have anything in particular to do with airflow. Bad name.

#define ON_BORDER 1   // item has priority to check when entering or leaving
#define IMPASSABLE 2  // item will make things auto_fail on prox checks through it
#define KEEP_DIR 4 //When moved, object will not turn to face its direction of movement.


//sharpness flags
#define SHARP_TIP 		(1) // Has a pointy-stabby end, such as a syringe or a knife tip.
#define SHARP_BLADE		(1<<1) // Has a blade long and thin enough to slice something with.
#define SERRATED_BLADE	(1<<2) // Has saw-like teeth to cut through harder materials, however messily. The serrated edge may not necessarily be sharp!
#define CHOPWOOD		(1<<3) // Kind of an abstract one: The implement is suitable to chop wood with. Essentially a saw or something big enough.
#define INSULATED_EDGE 	(1<<4) // One of the edges of this thing is insulated, even though the rest of it isn't.
#define HOT_EDGE 		(1<<5) // The blade of this thing can produce enough heat to melt through things, even if not sharp.
#define CUT_WALL 		(1<<6) //Will cut through walls and girders when the item has this flag
#define CUT_AIRLOCK 	(1<<7) //Will cut through airlocks when the item has this flag

//flags for pass_flags
#define PASSTABLE	(1)
#define PASSGLASS	(1<<1)
#define PASSGRILLE	(1<<2)
#define PASSMOB		(1<<3)
#define PASSBLOB	(1<<4)
#define PASSMACHINE	(1<<5) //computers, vending machines, rnd machines
#define PASSDOOR	(1<<6) //not just airlocks, but also firelocks, windoors etc
#define PASSGIRDER	(1<<7)
#define PASSRAILING (1<<8)
#define PASSFLAPS   (1<<9)

#define PASSALL		(~0) //bolt of pain


/*
	These defines are used specifically with the atom/movable/languages bitmask.
	They are used in atom/movable/Hear() and atom/movable/say() to determine whether hearers can understand a message.

	They also have a secondary use in to_bump() code for living mobs, in the mob_bump_flag and mob_swap_flags/mob_push_flags vars
*/

#define HUMAN 			(1)
#define MONKEY 			(1<<1)
#define ALIEN 			(1<<2)
#define ROBOT 			(1<<3)
#define SLIME 			(1<<4)
#define SIMPLE_ANIMAL 	(1<<5)

#define ALLMOBS 		(~0)

//turf-only flags
#define NOJAUNT			(1)
#define NO_MINIMAP  	(1<<1) //Invisible to minimaps (fuck minimaps)
#define NO_LAVA_GEN 	(1<<2) // Blocks lava rivers being generated on the turf
#define NO_RUINS 		(1<<3) // Blocks ruins spawning on the turf
#define NO_FLORA 		(1<<4) // Prevents plants from growing
#define NO_LOOT 		(1<<5) // No loot spawning here
#define DEFER_EDGING	(1<<6) // Skip adding edges on init
#define SHUTTLE_TURF	(1<<7) // Turf is part of a shuttle

//turf edge flags
#define EDGE_CARDINAL		1<<1 // edges on cardinals only
#define EDGE_OUTER_DIAGONAL 1<<2 // on an outside corner
#define EDGE_INNER_DIAGONAL 1<<3 // on an inside corner
#define EDGE_THREEFOLD		1<<4 // inside of two inner corners
#define ALL_EDGES EDGE_CARDINAL|EDGE_OUTER_DIAGONAL|EDGE_INNER_DIAGONAL|EDGE_THREEFOLD


#define CAVE_FLOOR_EDGE_PRIORITY	1
#define SAND_EDGE_PRIORITY			2
#define GRASS_EDGE_PRIORITY			3
#define ROCK_EDGE_PRIORITY			4
#define WATER_EDGE_PRIORITY			5
#define DEEPWATER_EDGE_PRIORITY		6

//slots
#define slot_back 			1
#define slot_wear_mask 		2
#define slot_handcuffed 	3
#define slot_belt 			4
#define slot_wear_id 		5
#define slot_ears 			6
#define slot_glasses 		7
#define slot_gloves 		8
#define slot_head 			9
#define slot_shoes 			10
#define slot_wear_suit 		11
#define slot_w_uniform 		12
#define slot_l_store 		13
#define slot_r_store 		14
#define slot_s_store 		15
#define slot_in_backpack 	16
#define slot_legcuffed 		17
#define slot_legs 			18

//slots, but in string format.
#define slot_back_str 			"1"
#define slot_wear_mask_str 		"2"
#define slot_handcuffed_str 	"3"
#define slot_belt_str 			"4"
#define slot_wear_id_str 		"5"
#define slot_ears_str 			"6"
#define slot_glasses_str 		"7"
#define slot_gloves_str 		"8"
#define slot_head_str 			"9"
#define slot_shoes_str 			"10"
#define slot_wear_suit_str 		"11"
#define slot_w_uniform_str 		"12"
#define slot_l_store_str 		"13"
#define slot_r_store_str 		"14"
#define slot_s_store_str 		"15"
#define slot_in_backpack_str 	"16"
#define slot_legcuffed_str 		"17"
#define slot_legs_str 			"18"

#define ACCESSORY_ITEM "accessory item"
#define SURVIVAL_BOX "Survival Box"


#define is_valid_hand_index(index) ((index > 0) && (index <= held_items.len))

//Cant seem to find a mob bitflags area other than the powers one

// bitflags for mob parts

#define HEAD			(1)		//specifically the top of the head- imagine it as the scalp.
#define UPPER_TORSO		(1<<1)
#define LOWER_TORSO		(1<<2)
#define LEG_LEFT		(1<<3)
#define LEG_RIGHT		(1<<4)
#define FOOT_LEFT		(1<<5)
#define FOOT_RIGHT		(1<<6)
#define ARM_LEFT		(1<<7)
#define ARM_RIGHT		(1<<8)
#define HAND_LEFT		(1<<9)
#define HAND_RIGHT		(1<<10)
#define EYES			(1<<11)
#define MOUTH			(1<<12)
#define EARS			(1<<13)

#define TAIL			(1<<19)


// bitflags for clothing parts

#define FULL_TORSO		(UPPER_TORSO|LOWER_TORSO)
#define FACE			(EYES|MOUTH|BEARD)
#define BEARD			(1<<15)
#define FULL_HEAD		(HEAD|EYES|MOUTH|EARS)
#define LEGS			(LEG_LEFT|LEG_RIGHT)
#define FEET			(FOOT_LEFT|FOOT_RIGHT)
#define ARMS			(ARM_LEFT|ARM_RIGHT)
#define HANDS			(HAND_LEFT|HAND_RIGHT)
#define FULL_BODY		(FULL_HEAD|HANDS|FULL_TORSO|ARMS|FEET|LEGS)
#define IGNORE_INV		(1<<14) // Don't make stuff invisible


// bitflags for invisibility
// Used in body_parts_covered

#define HIDEGLOVES			HANDS
#define HIDEJUMPSUIT		(ARMS|LEGS|FULL_TORSO)
#define HIDESHOES			FEET
#define HIDEMASK			FACE
#define HIDEEARS			EARS
#define HIDEEYES			EYES
#define HIDEFACE			FACE
#define HIDETAIL			TAIL
#define HIDEHEADHAIR 		(1<<16)
#define MASKHEADHAIR		(1<<17)
#define HIDEBEARDHAIR		BEARD
#define HIDEHAIR			(HIDEHEADHAIR|HIDEBEARDHAIR)
#define	HIDESUITSTORAGE		LOWER_TORSO
#define	HIDEBACK			(1<<18)

// bitflags for the percentual amount of protection a piece of clothing which covers the body part offers.
// Used with human/proc/get_heat_protection() and human/proc/get_cold_protection() as well as calculate_affecting_pressure() now
// The values here should add up to 1.
// Hands and feet have 2.5%, arms and legs 7.5%, each of the torso parts has 15%, and each of the head parts has 7.5%

#define COVER_PROTECTION_HEAD			0.075
#define COVER_PROTECTION_EYES			0.075
#define COVER_PROTECTION_MOUTH			0.075
#define COVER_PROTECTION_EARS			0.075

#define COVER_PROTECTION_UPPER_TORSO	0.15
#define COVER_PROTECTION_LOWER_TORSO	0.15
#define COVER_PROTECTION_LEG_LEFT		0.075
#define COVER_PROTECTION_LEG_RIGHT		0.075
#define COVER_PROTECTION_FOOT_LEFT		0.025
#define COVER_PROTECTION_FOOT_RIGHT		0.025
#define COVER_PROTECTION_ARM_LEFT		0.075
#define COVER_PROTECTION_ARM_RIGHT		0.075
#define COVER_PROTECTION_HAND_LEFT		0.025
#define COVER_PROTECTION_HAND_RIGHT		0.025

var/global/list/BODY_PARTS = list(HEAD,EYES,EARS,MOUTH,UPPER_TORSO,LOWER_TORSO,LEG_RIGHT,LEG_LEFT,FOOT_LEFT,FOOT_RIGHT,ARM_LEFT,ARM_RIGHT,HAND_LEFT,HAND_RIGHT)
var/global/list/BODY_COVER_VALUE_LIST=list("[HEAD]" = COVER_PROTECTION_HEAD,"[EYES]" = COVER_PROTECTION_EYES,"[EARS]" = COVER_PROTECTION_EARS, "[MOUTH]" = COVER_PROTECTION_MOUTH, "[UPPER_TORSO]" = COVER_PROTECTION_UPPER_TORSO,"[LOWER_TORSO]" = COVER_PROTECTION_LOWER_TORSO,"[LEG_LEFT]" = COVER_PROTECTION_LEG_LEFT,"[LEG_RIGHT]" = COVER_PROTECTION_LEG_RIGHT,"[FOOT_LEFT]" = COVER_PROTECTION_FOOT_LEFT,"[FOOT_RIGHT]" = COVER_PROTECTION_FOOT_RIGHT,"[ARM_LEFT]" = COVER_PROTECTION_ARM_LEFT,"[ARM_RIGHT]" = COVER_PROTECTION_ARM_RIGHT,"[HAND_LEFT]" = COVER_PROTECTION_HAND_LEFT,"[HAND_RIGHT]" = COVER_PROTECTION_HAND_RIGHT)

// String identifiers for associative list lookup

// mob/var/list/mutations

// Used in preferences.
#define DISABILITY_FLAG_NEARSIGHTED (1)
#define DISABILITY_FLAG_FAT         (1<<1)
#define DISABILITY_FLAG_EPILEPTIC   (1<<2)
#define DISABILITY_FLAG_DEAF        (1<<3)
#define DISABILITY_FLAG_BLIND       (1<<4)
#define DISABILITY_FLAG_MUTE		(1<<5)
#define DISABILITY_FLAG_VEGAN		(1<<6)
#define DISABILITY_FLAG_ASTHMA 		(1<<7)
#define DISABILITY_FLAG_LACTOSE		(1<<8)
#define DISABILITY_FLAG_LISP		(1<<9)
#define DISABILITY_FLAG_ANEMIA		(1<<10)
#define DISABILITY_FLAG_EHS			(1<<11)

///////////////////////////////////////
// MUTATIONS
///////////////////////////////////////

#define M_CHECK_ALL		1
#define M_CHECK_JOB		2

// Generic mutations:
#define	M_TK			1
#define M_RESIST_COLD	2
#define M_XRAY			3
#define M_HULK			4
#define M_CLUMSY		5
#define M_FAT			6
#define M_HUSK			7
#define M_NOCLONE		8

// Extra powers:
#define M_LASER			9 	// harm intent - click anywhere to shoot lasers from eyes
#define M_CLAWS			10	// Deal extra damage with punches (but without gloves), can butcher animals without tools
#define M_BEAK			11	// Can buther animals without tools
#define M_TALONS		12  // Bonus kick damage
#define M_STONE_SKIN	13  // hard skin
#define M_THERMALS		14	//see mobs through walls
#define M_CHARGE		15	//charge at a target, knocking them down and dealing damage

//Dunno where those originally came from but they're all unused.
//Leaving their comments here in case maybe they inspire someone to code them in
//#define HEAL			12 	// (Not implemented) healing people with hands
//#define SHADOW		13 	// (Not implemented) shadow teleportation (create in/out portals anywhere) (25%)
//#define SCREAM		14 	// (Not implemented) supersonic screaming (25%)
//#define EXPLOSIVE		15 	// (Not implemented) exploding on-demand (15%)
//#define REGENERATION	16 	// (Not implemented) superhuman regeneration (30%)
//#define REPROCESSOR	17 	// (Not implemented) eat anything (50%)
//#define SHAPESHIFTING	18 	// (Not implemented) take on the appearance of anything (40%)
//#define PHASING		19 	// (Not implemented) ability to phase through walls (40%)
//#define SHIELD		20 	// (Not implemented) shielding from all projectile attacks (30%)
//#define SHOCKWAVE		21 	// (Not implemented) attack a nearby tile and cause a massive shockwave, knocking most people on their asses (25%)
//#define ELECTRICITY	22 	// (Not implemented) ability to shoot electric attacks (15%)

//2spooky
#define M_SKELETON 		29

// Other Mutations:
#define M_NO_BREATH		100 	// no need to breathe
#define M_REMOTE_VIEW	101 	// remote viewing
#define M_REGEN			102 	// health regen
#define M_RUN			103 	// no slowdown
#define M_TELEPATHY		104 	// remote talking
#define M_MORPH			105 	// changing appearance
#define M_RESIST_HEAT	106 	// heat resistance
#define M_HALLUCINATE	107 	// hallucinations
#define M_FINGERPRINTS	108 	// no fingerprints
#define M_NO_SHOCK		109 	// insulated hands
#define M_DWARF			110 	// table climbing
#define M_UNBURNABLE	111		// can't get set on fire

// Goon muts
#define M_TOXIC_FARTS   201		// Duh
#define M_STRONG        202		// (Nothing)
#define M_SOBER         203		// Increased alcohol metabolism
#define M_PSY_RESIST	204		// Block remoteview
#define M_SUPER_FART    205		// Duh
#define M_SMILE         206		// :)
#define M_ELVIS         207		// You ain't nothin' but a hound dog.
#define M_HORNS         208
#define M_SWEDE			209
#define M_CHAV			210

// /vg/ muts
#define M_LOUD			308		// CAUSES INTENSE YELLING
#define M_WHISPER		309		// causes quiet whispering
#define M_DIZZY			310		// Trippy.
#define M_SANS			311		// IF YOU SEE THIS WHILST BROWSING CODE, YOU HAVE BEEN VISITED BY: THE FONT OF SHITPOSTING. GREAT LUCK AND WEALTH WILL COME TO YOU, BUT ONLY IF YOU SAY 'I love comic sans' IN YOUR PR.
#define M_FARSIGHT		312		// Increases mob's view range by 2
#define M_NOIR			313		// aww yis detective noir
#define M_VEGAN			314
#define M_ASTHMA		315
#define M_LACTOSE		316

var/global/list/NOIRMATRIX = list(0.33,0.33,0.33,0,\
				 				  0.33,0.33,0.33,0,\
								  0.33,0.33,0.33,0,\
								  0.00,0.00,0.00,1,\
								  0.00,0.00,0.00,0)

// Bustanuts
#define M_HARDCORE      300

//disabilities
#define NEARSIGHTED		(1)
#define EPILEPSY		(1<<1)
#define COUGHING		(1<<2)
#define TOURETTES		(1<<3)
#define NERVOUS			(1<<4)
#define ASTHMA			(1<<5)
#define LACTOSE			(1<<6)
#define ANEMIA			(1<<7)
#define ELECTROSENSE	(1<<8)

//sdisabilities
#define BLIND			(1)
#define MUTE			(1<<1)
#define DEAF			(1<<2)

//mob/var/stat things
#define CONSCIOUS		0
#define UNCONSCIOUS		1
#define DEAD			2

// channel numbers for power
#define EQUIP			1
#define LIGHT			2
#define ENVIRON			3
#define TOTAL			4	//for total power used only
#define STATIC_EQUIP 	5
#define STATIC_LIGHT	6
#define STATIC_ENVIRON	7

// bitflags for machine stat variable
#define BROKEN			(1)
#define NOPOWER			(1<<1)
#define POWEROFF		(1<<2)	// unused
#define MAINT			(1<<3)	// under maintaince
#define EMPED			(1<<4)	// temporary broken by EMP pulse
#define FORCEDISABLE 	(1<<5) 	//disabled either via wire pulse, grid check, or malf ai
#define NOAICONTROL 	(1<<6)	//ai control disable


//bitflags for door switches.
#define OPEN	(1)
#define IDSCAN	(1<<1)
#define BOLTS	(1<<2)
#define SHOCK	(1<<3)
#define SAFE	(1<<4)

#define ENGINE_EJECT_Z	3

//metal, glass, rod stacks
#define MAX_STACK_AMOUNT_METAL	50
#define MAX_STACK_AMOUNT_GLASS	50
#define MAX_STACK_AMOUNT_RODS	60

#define INV_SLOT_SIGHT "sight_slot"
#define INV_SLOT_TOOL "tool_slot"

//#define IS_MODE_COMPILED(MODE) (ispath(text2path("/datum/gamemode/"+(MODE))))


var/list/global_mutations = list() // list of hidden mutation things

//Bluh shields


//Damage things	//TODO: merge these down to reduce on defines
//Way to waste perfectly good damagetype names (BRUTE) on this... If you were really worried about case sensitivity, you could have just used lowertext(damagetype) in the proc...
#define BRUTE		"brute"
#define BURN		"fire"
#define TOX			"tox"
#define OXY			"oxy"
#define CLONE		"clone"
#define HALLOSS		"halloss"
#define BRAIN 		"brain"

#define STUN		"stun"
#define WEAKEN		"weaken"
#define PARALYZE	"paralize"
#define IRRADIATE	"irradiate"
#define AGONY		"agony" // Added in PAIN!
#define STUTTER		"stutter"
#define EYE_BLUR	"eye_blur"
#define DROWSY		"drowsy"

#define CUT 		"cut"
#define BRUISE		"bruise"
#define SLUR 		"slur"

//intent flags yay
#define I_HELP		"help"
#define I_DISARM	"disarm"
#define I_GRAB		"grab"
#define I_HURT		"hurt"

//I hate adding defines like this but I'd much rather deal with bitflags than lists and string searches
#define SUICIDE_ACT_BRUTELOSS 	(1)
#define SUICIDE_ACT_FIRELOSS 	(1<<1)
#define SUICIDE_ACT_TOXLOSS 	(1<<2)
#define SUICIDE_ACT_OXYLOSS 	(1<<3)
#define SUICIDE_ACT_CUSTOM 		(1<<4)

//Bitflags defining which status effects could be or are inflicted on a mob
#define CANSTUN			(1)
#define CANKNOCKDOWN	(1<<1)
#define CANPARALYSE		(1<<2)
#define CANPUSH			(1<<3)
#define UNPACIFIABLE 	(1<<4)		//Immune to pacify effects.
#define PACIFIED	 	(1<<5)

#define GODMODE			(1<<12)
#define FAKEDEATH		(1<<13)	//Replaces stuff like changeling.changeling_fakedeath
#define BUDDHAMODE		(1<<14)
#define XENO_HOST		(1<<15)	//Tracks whether we're gonna be a baby alien's mummy.
#define ALWAYS_CRIT 	(1<<16)

var/static/list/scarySounds = list('sound/weapons/thudswoosh.ogg','sound/weapons/Taser.ogg','sound/weapons/armbomb.ogg','sound/voice/hiss1.ogg','sound/voice/hiss2.ogg','sound/voice/hiss3.ogg','sound/voice/hiss4.ogg','sound/voice/hiss5.ogg','sound/voice/hiss6.ogg','sound/effects/Glassbr1.ogg','sound/effects/Glassbr2.ogg','sound/effects/Glassbr3.ogg','sound/items/Welder.ogg','sound/items/Welder2.ogg','sound/machines/airlock.ogg','sound/effects/clownstep1.ogg','sound/effects/clownstep2.ogg')

//Grab levels
#define GRAB_PASSIVE	1
#define GRAB_AGGRESSIVE	2
#define GRAB_NECK		3
#define GRAB_UPGRADING	4
#define GRAB_KILL		5

//Security levels
#define SEC_LEVEL_RAINBOW	-1
#define SEC_LEVEL_GREEN		0
#define SEC_LEVEL_BLUE		1
#define SEC_LEVEL_RED		2
#define SEC_LEVEL_DELTA		3

#define TRANSITIONEDGE	7 //Distance from edge to move to another z-level
/*
var/list/liftable_structures = list(\

	/obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe, \
	/obj/machinery/constructable_frame, \
	/obj/machinery/portable_atmospherics/hydroponics, \
	/obj/machinery/computer, \
	/obj/machinery/optable, \
	/obj/structure/dispenser, \
	/obj/machinery/gibber, \
	/obj/machinery/microwave, \
	/obj/machinery/vending, \
	/obj/machinery/seed_extractor, \
	/obj/machinery/space_heater, \
	/obj/machinery/recharge_station, \
	/obj/machinery/flasher, \
	/obj/item/weapon/stool, \
	/obj/structure/closet, \
	/obj/machinery/photocopier, \
	/obj/structure/filingcabinet, \
	/obj/structure/reagent_dispensers, \
	/obj/machinery/portable_atmospherics/canister)
*/
//A set of constants used to determine which type of mute an admin wishes to apply:
//Please read and understand the muting/automuting stuff before changing these. MUTE_IC_AUTO etc = (MUTE_IC << 1)
//Therefore there needs to be a gap between the flags for the automute flags
#define MUTE_IC			(1)
#define MUTE_OOC		(1<<1)
#define MUTE_PRAY		(1<<2)
#define MUTE_ADMINHELP	(1<<3)
#define MUTE_DEADCHAT	(1<<4)
#define MUTE_ALL		(~0)

//Number of identical messages required to get the spam-prevention automute thing to trigger warnings and automutes
#define SPAM_TRIGGER_WARNING 5
#define SPAM_TRIGGER_AUTOMUTE 10

//Some constants for DB_Ban
#define BANTYPE_PERMA		1
#define BANTYPE_TEMP		2
#define BANTYPE_JOB_PERMA	3
#define BANTYPE_JOB_TEMP	4
#define BANTYPE_ANY_FULLBAN	5 //used to locate stuff to unban.
#define BANTYPE_APPEARANCE	6
#define BANTYPE_OOC_PERMA	7
#define BANTYPE_OOC_TEMP	8
#define BANTYPE_PAX_PERMA	9
#define BANTYPE_PAX_TEMP	10

#define SEE_INVISIBLE_MINIMUM 5

#define SEE_INVISIBLE_OBSERVER_NOLIGHTING 15	//Used by Ghosts when they click "Toggle Darkness".

#define INVISIBILITY_LIGHTING 20	//Used by the lighting_overlay. Any value bellow that one will let you see in the dark.

#define SEE_INVISIBLE_LIVING 25		//This what players have by default.

#define SEE_INVISIBLE_LEVEL_ONE 35	//Used by mobs under certain conditions.
#define INVISIBILITY_LEVEL_ONE 35	//Used by infrared beams and turrets inside their covers

#define SEE_INVISIBLE_LEVEL_TWO 45	//Used by mobs under certain conditions.
#define INVISIBILITY_LEVEL_TWO 45	//Used objects/spells

#define INVISIBILITY_OBSERVER 60	//Used by Ghosts.
#define SEE_INVISIBLE_OBSERVER 60	//Used by Ghosts.

#define INVISIBILITY_MAXIMUM 100

/*
FOR IN-GAME TESTING PURPOSES (var/sight bitflags)

BLIND		(1)
SEE_MOBS	(1<<2)
SEE_OBJS	(1<<3)
SEE_TURFS	(1<<4)
SEE_SELF	(1<<5)
SEE_INFRA	(1<<6)
SEE_PIXELS	(1<<8)
*/

// Object specific defines.
#define CANDLE_LUM 2 //For how bright candles are.


// Some mob defines below.
#define AI_CAMERA_LUMINOSITY 5

#define BORGMESON (1)
#define BORGTHERM (1<<1)
#define BORGXRAY  (1<<2)

//some arbitrary defines to be used by self-pruning global lists. (see master_controller)
#define PROCESS_KILL 26	//Used to trigger removal from a processing list

#define PROJECTILE_COLLISION_DEFAULT	0
#define PROJECTILE_COLLISION_MISS		1
#define PROJECTILE_COLLISION_BLOCKED	2
#define PROJECTILE_COLLISION_REBOUND	3
#define PROJECTILE_COLLISION_PORTAL		4

#define HOSTILE_STANCE_IDLE 		1
#define HOSTILE_STANCE_ALERT 		2
#define HOSTILE_STANCE_ATTACK 		3
#define HOSTILE_STANCE_ATTACKING 	4
#define HOSTILE_STANCE_TIRED 		5

#define BEE_ROAMING 		0
#define BEE_OUT_FOR_PLANTS 	1
#define BEE_OUT_FOR_ENEMIES 2
#define BEE_HEADING_HOME 	3
#define BEE_SWARM 			4
#define BEE_BUILDING 		5

#define BEE_STING_BLOCK		0
#define BEE_STING_PIERCE	1
#define BEE_STING_NORMAL	2

#define APIARY_WILDERNESS_NONE		0	// a regular apiary
#define APIARY_WILDERNESS_WILD		1	// can only harvest its content by breaking it, but bees will come outside to pollinate flowers as normal
#define APIARY_WILDERNESS_DANGER	2	// can only harvest its content by breaking it, and all bees that come outside will be angry

#define MAX_BEES_PER_SWARM	20
#define MAX_BEES_PER_HIVE	40
#define MAX_BEES_PER_NET	100
#define BEE_NET_MAX_RELEASE_SWARMS 3

#define BEE_WET_DURATION 30 SECONDS
#define BEE_WET_TURN_ANGLE 90
#define BEE_WET_STOMP_COUNT 5
#define BEE_WET_CRUSH_COUNT 2

#define BEE_STING_COUNT_MIN 1
#define BEE_STING_COUNT_MAX 7
#define BEE_HYPER_STING_COUNT_MIN 5
#define BEE_HYPER_STING_COUNT_MAX 20
#define BEE_STING_DEATH_DELAY 20 SECONDS
#define BEE_QUEEN_STING_CHANCE 10
#define BEE_QUEEN_STING_DAMAGE 10

#define BEE_CAMPFIRE_CALM_RANGE 3

#define CHILL_CUDDLE_CHANCE 20
#define CHILL_CUDDLE_COOLDOWN 10 SECONDS
#define CHILL_CUDDLE_WAX 1

#define BEE_STING_CHEM_FRACTION 0.25
#define BEE_HONEY_CHEM_FRACTION 0.5
#define BEE_POLLEN_MEMORY 30 SECONDS
#define BEE_POLLEN_STING_CHANCE 50
#define BEE_JUICY_CHEM_MULT 2
#define BEE_SLIPPERY_CHEM_MULT 4
#define BEE_THORNY_DAMAGE_BASE 0.5
#define BEE_THORNY_DAMAGE_MAX 15
#define BEE_THORNY_MESSAGE_COOLDOWN 10 SECONDS
#define BEE_COMB_COLOR_BLEND 0.5
#define BEE_APITOXIN_BASE 0.2
#define BEE_APITOXIN_POTENCY_DIVISOR 5000
#define HORNET_APITOXIN_RATIO 20
#define APITOXIN_METABOLISM 0.7
#define APITOXIN_HALLOSS_PER_TICK 1
#define APITOXIN_OXYLOSS_PER_TICK 1
#define APITOXIN_SYMPTOM_CHANCE 20

#define BEE_ENVIRONMENT_DAMAGE 1
#define BEE_HIVE_AIR_DEATH_FRACTION 0.1
#define BEE_HEAT_COMFORT_FRACTION 0.75
#define BEE_HEAT_SLOWDOWN_FACTOR 2
#define BEE_FAST_MOVE_DELAY 2
#define BEE_FAST_WALK_LAG_CHANGE_THRESHOLD 1
#define BEE_ENDURANCE_REFERENCE INSECT_GENOME_ENDURANCE
#define BEE_ENDURANCE_HALVING 50
#define BEE_ENDURANCE_MIN 10
#define BEE_ENDURANCE_MAX 200
#define BEE_KILL_ROUNDING_EPSILON 0.000001
#define BEE_HUNT_RANGE 7
#define BEE_HUNT_SCAN_INTERVAL 5
#define BEE_BLUESPACE_COOLDOWN (10 SECONDS)
#define BEE_BLUESPACE_MAX_SCATTER 5
#define BEE_BLUESPACE_PRECISE_POTENCY 100
#define BEE_SHOE_TELEPORT_RANGE 10
#define BEE_GAS_MIN_PRESSURE 5
#define BEE_GAS_CONSUME_AMOUNT 1
#define BEE_GAS_EXUDE_AMOUNT 1
#define BEE_GAS_EXCHANGE_SCALE 0.0001
#define BEE_TEMP_REFERENCE_SWARM 20
#define BEE_TEMP_ENERGY_SCALE (HYDRO_TRAY_TEMP_ENERGY_FACTOR / BEE_TEMP_REFERENCE_SWARM)
#define BEE_VORACIOUS_PEST_EAT 10
#define BEE_VORACIOUS_WEED_EAT 10
#define BEE_CARNIVORE_BEES_EATEN 1
#define BEE_BITE_DAMAGE 2
#define BEE_HEMATOPHAGE_BLOOD 1
#define BEE_BROOD_STAGES 3
#define BEE_BROOD_ROUNDING_EPSILON 0.000001
#define BEE_QUEEN_RANK_CHILL 0
#define BEE_QUEEN_RANK_BEE 1
#define BEE_QUEEN_RANK_HORNET 2
#define BEE_QUEEN_REJECTED 0
#define BEE_QUEEN_INSTALLED 1
#define BEE_QUEEN_LEAVING 2
#define BEE_QUEEN_SORT_TIME (1 SECONDS)
#define BEE_DISPLACE_INTERVAL (30 SECONDS)
#define BEE_RIVAL_QUEEN_LEAVE_TIME (30 SECONDS)
#define WASP_LARVA_NUTRIENT 5
#define WASP_LARVA_STARVE_CYCLES 3
#define WASP_LARVA_PER_RAID 3
#define BEE_EXILE_WORKERS 10
#define BEE_VINE_EXILE_WORKERS 5
#define BEE_CREEP_NEST_CHANCE 10
#define BEE_VINE_NEST_CHANCE 25
#define BEE_HARVEST_QUEEN_CHANCE 10
#define BEE_NUTRITION_MIN_FACTOR 0.25
#define BEE_NUTRITION_MAX_FACTOR 2
#define BEE_LIFESPAN_UNIT (60 SECONDS)
#define BEE_TOX_AFFINITY_MIN 0
#define BEE_TOX_AFFINITY_MID 5
#define BEE_TOX_AFFINITY_MAX 10
#define BEE_LIGHT_LEVEL_MAX 10
#define BEE_LIGHT_LEVEL_DEFAULT (BEE_LIGHT_LEVEL_MAX / 2)
#define BEE_LIGHT_ERRATIC_MAX_CHANCE 50
#define BEE_LARVAL_RANGE_MIN 1
#define BEE_LARVAL_RANGE_MAX 5
#define BEE_LARVAL_POTENCY_MAX 200
#define LARVAL_STARVE_DAMAGE 5
#define BEE_SMOKER_MAX_FUEL 10
#define BEE_SMOKER_FUEL_PER_PLANK 5
#define BEE_SMOKER_FUEL_PER_PAPER 1
#define BEE_SMOKER_FUEL_PER_PUFF 1
#define BEE_SMOKER_RANGE 3
#define BEE_SMOKER_PUFF_TILES 5
#define BEE_SMOKER_METAL_COST 5
#define BEE_EGG_NUTRIMENT 2
#define BEE_EGGS_MAX_AMOUNT 200
#define LANGSTROTH_WOOD_COST 10
#define LANGSTROTH_PLASTEEL_COST 5
#define LANGSTROTH_EGGS_PER_HARVEST 5
#define LIGNEOUS_COMB_WOOD 1
#define LIGNEOUS_NEST_WOOD 5
#define CBIOMASS_PER_BEE 5
#define CBIOMASS_PER_QUEEN 25
#define CBIOMASS_EXCHANGE_RATIO 3
#define CBIOMASS_EXCHANGE_CHUNK 100
#define BIOGEN_APITOXIN_CBIOMASS_COST 50
#define BIOGEN_APITOXIN_AMOUNT 5
#define BIOGEN_CHITOSAN_CBIOMASS_COST 25
#define BIOGEN_CHITOSAN_AMOUNT 10
#define BIOGEN_BEE_NET_CBIOMASS_COST 100
#define BIOGEN_BEE_SMOKER_CBIOMASS_COST 75

//for infestation events
#define LOC_KITCHEN 0
#define LOC_ATMOS 	1
#define LOC_INCIN 	2
#define LOC_CHAPEL 	3
#define LOC_LIBRARY 4
#define LOC_HYDRO 	5
#define LOC_VAULT 	6
#define LOC_TECH 	7

//-----------------------------------------------
#define VERM_MICE    	0
#define VERM_LIZARDS 	1
#define VERM_SPIDERS 	2
#define VERM_SLIMES  	3
#define VERM_BATS    	4
#define VERM_BORERS  	5
#define VERM_MIMICS  	6
#define VERM_ROACHES 	7
#define VERM_GREMLINS 	8
#define VERM_BEES 		9
#define VERM_HORNETS 	10
#define VERM_SYPHONER 	11
#define VERM_GREMTIDE 	12
#define VERM_CRABS 		13
#define VERM_DIONA 		14
#define VERM_MUSHMEN 	15
#define VERM_FROGS 		16
#define VERM_SNAILS 	17
#define VERM_HEADCRABS 	18

#define VERM_MAX		18//keep updated
//-----------------------------------------------


#define MONSTER_BEAR    	0
#define MONSTER_CREATURE 	1
#define MONSTER_XENO 		2
#define MONSTER_HIVEBOT  	3
#define MONSTER_ZOMBIE    	4
#define MONSTER_SKRITE  	5
#define MONSTER_SQUEEN  	6
#define MONSTER_FROG 		7
#define MONSTER_GOLIATH 	8
#define MONSTER_DAVID 		9
#define MONSTER_MADCRAB 	10
#define MONSTER_MEATBALLER 	11
#define MONSTER_BIG_ROACH 	12
#define MONSTER_ROACH_QUEEN 13

#define ROUNDSTART_LOGOUT_REPORT_TIME 6000 //Amount of time (in deciseconds) after the rounds starts, that the player disconnect report is issued.

// Special 'weapons', used in damage procs
#define WPN_HIGH_BODY_TEMP "High Body Temperature"
#define WPN_LOW_BODY_TEMP  "Low Body Temperature"
#define RAD_INTERNAL "Radiation internal application"
#define RAD_EXTERNAL "Radiation external application"

///////////////////ORGAN DEFINES///////////////////

#define ORGAN_CUT_AWAY			(1)
#define ORGAN_GAUZED			(1<<1)
#define ORGAN_ATTACHABLE		(1<<2)
#define ORGAN_BLEEDING			(1<<3)

#define ORGAN_BROKEN			(1<<5)
#define ORGAN_DESTROYED			(1<<6)
#define ORGAN_ROBOT				(1<<7)
#define ORGAN_SPLINTED			(1<<8)
#define SALVED					(1<<9)
#define ORGAN_DEAD				(1<<10)
#define ORGAN_MUTATED			(1<<11)
#define ORGAN_PEG				(1<<12) // ROB'S MAGICAL PEGLEGS v2
#define ORGAN_MALFUNCTIONING 	(1<<13)

#define SURGERY_SUCCESS_NORMAL 0
#define SURGERY_SUCCESS_ALWAYS 1
#define SURGERY_SUCCESS_NEVER  2

//Admin Permissions
//Please don't edit these values without speaking to [current /vg/ host here] first
//Currently at the limit for rank bitflags, if any are needed to be added in the future then consider replacement of R_MOD as we don't use it at time of writing, or merge R_STEALTH into R_ADMIN.

#define R_BUILDMODE		(1)
#define R_ADMIN			(1<<1)
#define R_BAN			(1<<2)
#define R_FUN			(1<<3)
#define R_SERVER		(1<<4)
#define R_DEBUG			(1<<5)
#define R_POSSESS		(1<<6)
#define R_PERMISSIONS	(1<<7)
#define R_STEALTH		(1<<8)
#define R_REJUVENATE	(1<<9)
#define R_VAREDIT		(1<<10)
#define R_SOUNDS		(1<<11)
#define R_SPAWN			(1<<12)
#define R_MOD			(1<<13)
#define R_ADMINBUS		(1<<14)
#define R_POLLING		(1<<15)

#define R_MAXPERMISSION (1<<15) //This holds the maximum value for a permission. It is used in iteration, so keep it updated.

#define R_HOST			((1<<16) - 1)//I'm sure there's a reason for it not just being (1<<16), there probably isn't though

//Preference toggles
#define SOUND_ADMINHELP	(1)
#define SOUND_MIDI		(1<<1)
#define SOUND_AMBIENCE	(1<<2)
#define SOUND_LOBBY		(1<<3)
#define CHAT_OOC		(1<<4)
#define CHAT_DEAD		(1<<5)
#define CHAT_GHOSTEARS	(1<<6)
#define CHAT_GHOSTSIGHT	(1<<7)
#define CHAT_PRAYER		(1<<8)
#define CHAT_RADIO		(1<<9)
#define CHAT_ATTACKLOGS	(1<<10)
#define CHAT_DEBUGLOGS	(1<<11)
#define CHAT_LOOC		(1<<12)
#define CHAT_GHOSTRADIO (1<<13)
#define SOUND_STREAMING (1<<14) // /vg/
#define CHAT_GHOSTPDA   (1<<15)
#define AUTO_DEADMIN	(1<<16)

#define TOGGLES_DEFAULT (SOUND_ADMINHELP|SOUND_MIDI|SOUND_AMBIENCE|SOUND_LOBBY|CHAT_OOC|CHAT_DEAD|CHAT_GHOSTEARS|CHAT_GHOSTSIGHT|CHAT_PRAYER|CHAT_RADIO|CHAT_ATTACKLOGS|CHAT_LOOC|SOUND_STREAMING)

//////////////////////////////////
// ROLES 2.0
//////////////////////////////////
// First bit is no/yes.
// Second bit is persistence (save to char prefs).
// Third bit is whether we polled for that role yet.
#define ROLEPREF_ENABLE         (1) // Enable role for this character.
#define ROLEPREF_PERSIST        (1<<1) // Used to flag a pref as Always/Never
#define ROLEPREF_POLLED         (1<<2) // Have we polled this guy?
#define ROLEPREF_SAVE           (1<<3) // Flag the pref to be saved permanently.

#define ROLEPREF_NEVER   ROLEPREF_PERSIST
#define ROLEPREF_NO      0
#define ROLEPREF_YES     ROLEPREF_ENABLE
#define ROLEPREF_ALWAYS  (ROLEPREF_ENABLE|ROLEPREF_PERSIST)

// Masks.
#define ROLEPREF_VALMASK  3 // 0b00000011 - Used to get ROLEPREF flags without the ROLEPREF_POLLED and ROLEPREF_SAVE bits

// Should correspond to jobbans, too.
#define ROLE_BORER      	"borer"
#define ROLE_PAI        	"pAI"
#define ROLE_PLANT      	"Dionaea"
#define ROLE_POSIBRAIN  	"posibrain"
#define ROLE_MINOR			"minor roles"
#define ROLE_ALIEN			"xenomorph"
#define ROLE_STRIKE			"striketeam"
#define ROLE_PRISONER		"prisoner"
#define ROLE_GRUE			"grue"

#define AGE_MIN 17			//youngest a character can be
#define AGE_MAX 85			//oldest a character can be

#define LEFT 1
#define RIGHT 2

// for secHUDs and medHUDs and variants. The number is the location of the image on the list hud_list of humans.
#define HEALTH_HUD          "health" // a simple line rounding the mob's number health
#define STATUS_HUD          "status" // alive, dead, diseased, etc.
#define PHYSRECORD_HUD		"p_record" // what medbay has set your records to
#define MENTRECORD_HUD		"m_record" // what medbay has set your records to
#define ID_HUD              "id" // the job asigned to your ID
#define WAGE_HUD			"wage" // the wage assigned to your ID
#define WANTED_HUD          "wanted" // wanted, released, parroled, security status
#define IMPLOYAL_HUD		"imployal" // loyality implant
#define IMPCHEM_HUD		    "impchem" // chemical implant
#define IMPHOLY_HUD		    "impholy" // holy implant
#define IMPTRACK_HUD		"imptrack" // tracking implant
#define SPECIALROLE_HUD 	"specialrole" // AntagHUD image
#define STATUS_HUD_OOC		"status_ooc" // STATUS_HUD without virus db check for someone being ill.
#define DIAG_HEALTH_HUD		"diag_health" // Diagnostic HUD - health bar
#define DIAG_CELL_HUD		"diag_cell" // Diagnostic HUD - power cell status for cyborgs, mechs
#define CONSTRUCT_HUD		"const_health" // Artificer HUD
#define CONVERSION_HUD		"convertibility" // Convertibility HUD

// Hypothermia - using the swiss staging system. - called by the proc undergoing_hypothermia() in handle_hypothermia.dm
#define NO_HYPOTHERMIA			0	// >35C   - Fine
#define MILD_HYPOTHERMIA		1	// 32-35C - Awake and shivering
#define MODERATE_HYPOTHERMIA	2	// 28-35C - Drowsy, not shivering.
#define SEVERE_HYPOTHERMIA 		3	// 20-28C - Unconcious, not shivering
#define PROFOUND_HYPOTHERMIA 	4	// <20C   - No vital signs.

//Pulse levels, very simplified
#define PULSE_NONE		0	//so !M.pulse checks would be possible
#define PULSE_2SLOW		1	//20-40 bpm
#define PULSE_SLOW		2	//40-60 bpm
#define PULSE_NORM		3	//60-90 bpm
#define PULSE_FAST		4	//90-120 bpm
#define PULSE_2FAST		5	//>120 bpm
#define PULSE_THREADY	6	//occurs during hypovolemic shock

//proc/get_pulse methods
#define GETPULSE_HAND	0	//less accurate (hand)
#define GETPULSE_TOOL	1	//more accurate (med scanner, sleeper, etc)

var/list/RESTRICTED_CAMERA_NETWORKS = list( //Those networks can only be accessed by preexisting terminals. AIs and new terminals can't use them.
	CAMERANET_THUNDER,
	CAMERANET_ERT,
	CAMERANET_NUKE,
	CAMERANET_CREED,
	CAMERANET_MOTHERSHIPLAB
	)

//Generic species flags.
#define WHITELISTED 		(1)	//species that don't break player preferences available to admins only
#define PLAYABLE 			(1<<1)		//species available to players
#define NO_BREATHE 			(1<<2)
#define NO_SCAN 			(1<<3)
#define NO_PAIN 			(1<<4)
#define IS_SLOW 			(1<<5)
#define IS_PLANT 			(1<<6)
#define RAD_ABSORB 			(1<<7)
#define REQUIRE_LIGHT 		(1<<8)
#define HYPOTHERMIA_IMMUNE 	(1<<9)
#define PLASMA_IMMUNE 		(1<<10)
#define RAD_GLOW 			(1<<11)
#define ELECTRIC_HEAL 		(1<<12)
#define SPECIES_NO_MOUTH 	(1<<13)
//#define REQUIRE_DARK 		(1<<14)
#define RAD_IMMUNE 			(1<<15)
#define EMAG_CLONEABLE 		(1<<16)	//Can be selected as a species by an emagged cloning console.

//Species anatomical flags.
#define HAS_SKIN_TONE 		(1)
#define HAS_LIPS 			(1<<1)
#define HAS_UNDERWEAR 		(1<<2)
#define HAS_TAIL 			(1<<3)
#define CAN_BE_FAT 			(1<<4)
#define IS_BULKY 			(1<<5) //can't wear exosuits, gloves, masks, or hardsuits
#define NO_SKIN 			(1<<6)
#define NO_BLOOD 			(1<<7)
#define HAS_SWEAT_GLANDS 	(1<<8)
#define NO_BONES 			(1<<9)
#define NO_STRUCTURE 		(1<<10)	//no vessels, muscles, or any sort of internal structure, uniform throughout
#define MULTICOLOR 			(1<<11)	//skin color is unique rather than tone variation
#define ACID4WATER 			(1<<12) //Acid now acts like water, and vice versa.
#define NO_BALD 			(1<<13) //cannot lose hair through being shaved/radiation/etc
#define RGBSKINTONE 		(1<<14)
#define HAS_ICON_SKIN_TONE 	(1<<15)
#define CAN_BE_FBP 			(1<<16)

var/default_colour_matrix = list(1,0,0,0,\
								 0,1,0,0,\
								 0,0,1,0,\
								 0,0,0,1)

//species chemical flags
#define NO_DRINK 	(1)
#define NO_EAT 		(1<<1)
#define NO_SPLASH 	(1<<2)
#define NO_INJECT 	(1<<3)
#define NO_CRYO 	(1<<4)


// from bay station
#define INFECTION_LEVEL_ONE 100
#define INFECTION_LEVEL_TWO 500
#define INFECTION_LEVEL_THREE 1000

//Diseases, Virus, Antigens
#define	SPREAD_BLOOD	(1)//can be extracted from the carrier's blood, all diseases have this by default.
#define	SPREAD_CONTACT	(1<<1)//touching or bumping into someone may transmit the virus, virus can survive on items for a while. gloves lower the chance of transmission.
#define	SPREAD_AIRBORNE	(1<<2)//carrier mobs will periodically release invisible clouds that carry the virus to adjacent mobs that can breath it.
#define SPREAD_COLONY 	(1<<3) //like contact, but only spreads to suited individuals or pressure-resistant clothing.
#define SPREAD_MEMETIC 	(1<<4) //spreads on hearing, doesn't appear on goggles


#define EFFECT_DANGER_HELPFUL	"0"
#define EFFECT_DANGER_FLAVOR	"1"
#define EFFECT_DANGER_ANNOYING	"2"
#define EFFECT_DANGER_HINDRANCE	"3"
#define EFFECT_DANGER_HARMFUL	"4"
#define EFFECT_DANGER_DEADLY	"5"

#define	ANTIGEN_BLOOD	"blood"
#define	ANTIGEN_COMMON	"common"
#define	ANTIGEN_RARE	"rare"
#define	ANTIGEN_ALIEN	"alien"
#define ANTIGEN_SPECIAL "special"

//blood antigens
#define	ANTIGEN_O	"O"
#define	ANTIGEN_A	"A"
#define	ANTIGEN_B	"B"
#define	ANTIGEN_RH	"Rh"
//common antigens
#define	ANTIGEN_Q	"Q"
#define	ANTIGEN_U	"U"
#define	ANTIGEN_V	"V"
//rare antigens
#define	ANTIGEN_M	"M"
#define	ANTIGEN_N	"N"
#define	ANTIGEN_P	"P"
//alien antigens
#define	ANTIGEN_X	"X"
#define	ANTIGEN_Y	"Y"
#define	ANTIGEN_Z	"Z"
//cult antigen
#define ANTIGEN_CULT	"C"


//Language flags.
//#define WHITELISTED 				(1)  // Language is available if the speaker is whitelisted. Used in species flags
#define RESTRICTED 					(1<<1)  // Language can only be accquired by spawning or an admin.
#define CAN_BE_SECONDARY_LANGUAGE 	(1<<2)	// Language is available on character setup as secondary language.
#define NONORAL 					(1<<3)	//Language is spoken without using the mouth, so can be spoken while muzzled.

// Hairstyle flags
#define HAIRSTYLE_CANTRIP 1 // 5% chance of tripping your stupid ass if you're running.

// equip_to_slot_if_possible flags
#define EQUIP_FAILACTION_NOTHING 0
#define EQUIP_FAILACTION_DELETE  1
#define EQUIP_FAILACTION_DROP    2

//mob_can_equip flags
#define CANNOT_EQUIP 			 0
#define CAN_EQUIP 				 1
#define CAN_EQUIP_BUT_SLOT_TAKEN 2


#define STARTING_BLOOD 10

#define VAMP_FAILURE -1

// canGhost(Read|Write) flags
#define PERMIT_ALL 1

// Bay fixed recursive_mob_check (so shit can hear things from inside a container)
// Unfortunately, it created incredible amounts of lag.
// Comment the following line if you want it anyway.
#define USE_BROKEN_RECURSIVE_MOBCHECK


//////////////////
// RECYCLING SHIT
//////////////////

// Sorting categories
#define NOT_RECYCLABLE   0
#define RECYK_MISC       1
#define RECYK_GLASS      2
#define RECYK_BIOLOGICAL 3
#define RECYK_METAL      4
#define RECYK_ELECTRONIC 5
#define RECYK_WOOD       6
#define RECYK_PLASTIC    7
#define RECYK_FABRIC     8
#define RECYK_WAX	     9
#define RECYK_CARDBOARD	 10

////////////////
// job.info_flags
#define JINFO_SILICON 1 // Silicon job

// The default value for all uses of set background. Set background can cause gradual lag and is recommended you only turn this on if necessary.
// 1 will enable set background. 0 will disable set background.
#define BACKGROUND_ENABLED 0

// multitool_topic() shit
#define MT_ERROR  -1
#define MT_UPDATE 1
#define MT_REINIT 2

//////////////////
// FIRE
//////////////////

// high heating value for burning objects, assuming perfect combustion (MJ/kg)
#define HHV_WOOD 18.0
#define HHV_PLASTIC 46.4 // Polypropylene
#define HHV_FABRIC 19.4 // Cotton
#define HHV_WAX 42.0 // Paraffin wax
#define HHV_BIOLOGICAL 38.0 // Body fat

// combustion requires about 14% oxygen concentration
#define MINOXY2BURN 0.14

// minimum burn time
#define MIN_BURN_TIME 3 SECONDS

// stoichiometric combustion ratios in oxygen
#define FUEL_OX_RATIO_WOOD (1/6) // C6H10O5 (cellulose)
#define FUEL_OX_RATIO_PLASTIC (2/9) // C3H6 ((poly)propylene)
#define FUEL_OX_RATIO_FABRIC (1/6) // C6H10O5 (cellulose)
#define FUEL_OX_RATIO_WAX (1/38) // C25H52 (paraffin wax)
#define FUEL_OX_RATIO_BIOLOGICAL (1/78) // C55H104O6 ("average" triglyceride)

// maximum flame temperature (K)
#define FLAME_TEMPERATURE_WOOD 1300.15
#define FLAME_TEMPERATURE_PLASTIC 1773.15
#define FLAME_TEMPERATURE_FABRIC 1073.15
#define FLAME_TEMPERATURE_WAX 973.15
#define FLAME_TEMPERATURE_BIOLOGICAL 1173.15

// molecular weight (km/mol)
#define MOLECULAR_WEIGHT_WOOD 0.16
#define MOLECULAR_WEIGHT_PLASTIC 0.042
#define MOLECULAR_WEIGHT_FABRIC 0.16
#define MOLECULAR_WEIGHT_WAX 0.35
#define MOLECULAR_WEIGHT_BIOLOGICAL 0.86

// Autoignition temperatures (K)
#define AUTOIGNITION_WOOD  573.15
#define AUTOIGNITION_PLASTIC 661.15 //polypropylene
#define AUTOIGNITION_FABRIC 523.15
#define AUTOIGNITION_WAX 518.15
#define AUTOIGNITION_BIOLOGICAL 633.15 //animal fat
#define AUTOIGNITION_WELDERFUEL 561.15 //butane
#define AUTOIGNITION_TRIGGER 500.00 //temperature at which an area begins checking for autoignition
#define SMOULDER_TEMPERATURE_RATIO 0.75 //an item starts to smoke at this part of its autoignition temperature

// flame sizes (% of cell volume occupied by a flame)
#define SMALL_FLAME 25 //a match, a candle, or a lighter (1% chance to ignite)
#define MEDIUM_FLAME 250 //a single burning object on the ground (10%)
#define LARGE_FLAME 675 //a healthy campfire (25%)
#define FULL_FLAME 2500 //floor to ceiling flames

//////////////////

// snow business
#define SNOWBALL_MINIMALTEMP 265	//about -10°C, the minimal temperature at which a thrown snowball can cool you down.
#define SNOWBALL_TIMELIMIT 400	//in deciseconds, how long after being spawn does the snowball disappears if it hasn't been picked up

#define SNOWSPREAD_MAXTEMP 296.15	//23°C, the maximal temperature (in Kelvin) at which cosmic snow will spread to adjacent tiles
#define COSMICSNOW_MINIMALTEMP 233	//-40°C, the lowest temperature at which Cosmic snow will cool down its surroundings

//the following defines refer to the number of cosmic snow tiles in the world.
#define COSMICFREEZE_LEVEL_1 300	//Cosmic snow now has a chance to spawn a sappling upon spreading.
#define COSMICFREEZE_LEVEL_2 600	//Cosmic snow now has a chance to spawn a snowman upon spreading.
#define COSMICFREEZE_LEVEL_3 1400	//Pine Trees now has a chance to spawn a spiderling upon growing.
#define COSMICFREEZE_LEVEL_4 1500	//(triggered once per round) Space bears spawn around the station.
#define COSMICFREEZE_LEVEL_5 2200	//Pine Trees now have a chance to spawn a Space Bear upon growing.
#define COSMICFREEZE_END 2500	//All the snow procs come to a stop, snow no longer spread.


//used to define machine behaviour in attackbys and other code situations
#define EMAGGABLE		(1) //can we emag it? If this is flagged, the machine calls emag_act()
#define SCREWTOGGLE		(1<<1) //does it toggle panel_open when hit by a screwdriver?
#define CROWDESTROY		(1<<2) //does hitting a panel_open machine with a crowbar disassemble it?
#define WRENCHMOVE		(1<<3) //does hitting it with a wrench toggle its anchored state?
#define FIXED2WORK		(1<<4) //does it need to be anchored to work? Try to use this with WRENCHMOVE - hooks into power code
#define EJECTNOTDEL		(1<<5) //when we destroy the machine, does it remove all its items or destroy them?
#define WELD_FIXED		(1<<6) //if it is attacked by a welder and is anchored, it'll toggle between welded and unwelded to the floor
#define MULTITOOL_MENU	(1<<7) //if it has multitool menu functionality inherently
#define PURCHASER		(1<<8) //it connects to the centcom database at roundstart
#define WIREJACK		(1<<9) //can we wirejack it? if flagged, can_wirejack() returns TRUE and a pAI may hack it
#define SHUTTLEWRENCH	(1<<10) //if this flag exists, the computer can be wrenched on shuttle floors
#define SECUREDPANEL 	(1<<11) //it won't let you open the deconstruction panel if you don't have the linked account number. Originally used for custom vending machines
#define MULTIOUTPUT 	(1<<12) //Let's you set the output location with a multitool
#define UPGRADENOSCORE 	(1<<13) //Incase the machine use is nothing but malicious

#define MAX_N_OF_ITEMS 999 // Used for certain storage machinery, BYOND infinite loop detector doesn't look things over 1000.

//flags for computer behavior
#define NO_ONOFF_ANIMS 1

///////////////////////
///////RESEARCH////////
///////////////////////
//used in rdmachines, to define certain behaviours
//bitflags are my waifu - Comic

//NB TRUELOCKS should ONLY be used for machines that produce stuff that's not good in an emergency i.e. a gun fabricator. Be very careful with it
#define CONSOLECONTROL		(1)		//does the console control it? can't be interacted if not linked
#define HASOUTPUT			(1<<1)	//does it have an output? - mainly for fabricators
#define TAKESMATIN			(1<<2)	//does it takes materials (sheets) - mainly for fabricators
#define NANOTOUCH			(1<<3)	//does it have a nanoui when you smack it with your hand? - mainly for fabricators
#define HASMAT_OVER			(1<<4)	//does it have overlays for when you load materials in? - mainly for fabricators
#define ACCESS_EMAG			(1<<5)	//does it lose all its access when smacked by an emag? incompatible with CONSOLECONTROl, for obvious reasons
#define LOCKBOXES			(1<<6)	//does it spawn a lockbox around a design which is said to be locked? - for fabricators
#define TRUELOCKS			(1<<7) //does it make a truly locked lockbox? If not set, the lockboxes made are unlockable by any crew with an ID
#define IGNORE_MATS			(1<<8) //does it ignore material requirements for designs? - warning, can be OP
#define IGNORE_CHEMS		(1<<9) //does it ignore chemical requirements for designs? - also super OP
#define FAB_RECYCLER		(1<<10)//does it recycle materials from items? used for autolathe checks

// Mecca scanner flags
#define MECH_SCAN_FAIL		(1) 	// Cannot be scanned at all.
#define MECH_SCAN_ILLEGAL	(1<<1) // Can only be scanned by the antag scanner.
#define MECH_SCAN_ACCESS	(1<<2) // Can only be scanned with the access required for the machine
#define MECH_SCAN_GOONECODE (1<<3) // Cannot be scanned and gives a "this is closed source!" message on scan attempt.


// EMOTES!
#define VISIBLE 1
#define HEARABLE 2


// /vg/ - Pipeline processing (enables exploding pipes and whatnot)
// COMMENT OUT TO DISABLE
// #define ATMOS_PIPELINE_PROCESSING 1

#define MAXIMUM_FREQUENCY 1600
#define MINIMUM_FREQUENCY 1200

// /vg/ - Mining flags
#define DIG_ROCKS	(1)	//mining turfs - minerals, the asteroid stuff, you know
#define DIG_SOIL	(1<<1)	//dirt - this flag gives it shovel functionality
#define DIG_WALLS	(1<<2)	//metal station walls - not the mineral ones
#define DIG_RWALLS	(1<<3)	//reinforced station walls - beware

// For first investigation_log arg
// Easier to idiot-proof it this way.
#define I_HREFS    "hrefs"
#define I_NOTES    "notes"
#define I_NTSL     "ntsl"
#define I_SINGULO  "singulo"
#define I_ATMOS    "atmos"
#define I_CHEMS	   "chems"
#define I_WIRES    "wires"
#define I_GHOST    "poltergeist"
#define I_ARTIFACT "artifacts"
#define I_RCD      "RCD"


// delayNext() flags.
#define DELAY_MOVE    	(1)
#define DELAY_ATTACK  	(1<<1)
#define DELAY_SPECIAL 	(1<<2)
#define DELAY_THROW 	(1<<3)
#define DELAY_ALL (DELAY_MOVE|DELAY_ATTACK|DELAY_SPECIAL|DELAY_THROW)

//singularity defines
#define STAGE_ONE 	1
#define STAGE_TWO 	3
#define STAGE_THREE	5
#define STAGE_FOUR	7
#define STAGE_FIVE	9
#define STAGE_SUPER	11
#define STAGE_SSGSS	13

//Human Overlays Indexes/////////THIS DEFINES WHAT LAYERS APPEARS ON TOP OF OTHERS
#define FIRE_LAYER				26		//If you're on fire (/tg/ shit)
#define MUTANTRACE_LAYER		25		//TODO: make part of body?
#define TAIL_UNDERLIMBS_LAYER	24
#define LIMBS_LAYER				23
#define MUTATIONS_LAYER			22
#define DAMAGE_LAYER			21
#define UNIFORM_LAYER			20
#define SHOES_LAYER				19
#define GLOVES_LAYER			18
#define EARS_LAYER				17
#define SUIT_LAYER				16
#define GLASSES_LAYER			15
#define BELT_LAYER				14		//Possible make this an overlay of somethign required to wear a belt?
#define SUIT_STORE_LAYER		13
#define HAIR_LAYER				12		//TODO: make part of head layer?
#define GLASSES_OVER_HAIR_LAYER	11
#define TAIL_LAYER				10
#define FACEMASK_LAYER			9
#define HEAD_LAYER				8
#define BACK_LAYER				7		//Back should be above head so that headgear doesn't hides backpack when facing north
#define ID_LAYER				6		//IDs should be visible above suits and backpacks
#define HANDCUFF_LAYER			5
#define MUTUALCUFF_LAYER		4
#define LEGCUFF_LAYER			3
#define HAND_LAYER				2
#define TARGETED_LAYER			1		//BS12: Layer for the target overlay from weapon targeting system
#define TOTAL_LAYERS			26
//////////////////////////////////

//Snake stuff so leaderboard can see it too
#define PDA_APP_SNAKEII_MAXSPEED		9
#define PDA_APP_SNAKEII_MAXLABYRINTH	8

//Some alien checks for reagents for alien races.
#define IS_DIONA 	1
#define IS_VOX 		2
#define IS_PLASMA 	3
#define IS_GREY 	4


//Turf Construction defines
#define BUILD_SILENT_FAILURE -1		//We failed but don't give an error message
#define BUILD_FAILURE 		0				//We failed so give an error message
#define BUILD_SUCCESS 		1			//Looks for a lattice to build.
#define BUILD_IGNORE 		2		//Ignores the need for lattice to build.


#define ARENA_SETUP 	0	//under construction/resetting the arena
#define ARENA_AVAILABLE 1	//arena is ready for a new game
#define ARENA_INGAME 	2	//a game is currently being played in the arena
#define ARENA_ENDGAME 	3	//a game just finished and the arena is about to reset

// Languages
#define LANGUAGE_GALACTIC_COMMON "Galactic Common"
#define LANGUAGE_HUMAN "Sol Common"
#define LANGUAGE_UNATHI "Sinta'unathi"
#define LANGUAGE_CATBEAST "Siik'tajr"
#define LANGUAGE_SKRELLIAN "Skrellian"
#define LANGUAGE_ROOTSPEAK "Rootspeak"
#define LANGUAGE_TRADEBAND "Tradeband"
#define LANGUAGE_GUTTER "Gutter"
#define LANGUAGE_GREY "Grey"
#define LANGUAGE_XENO "Xenomorph"
#define LANGUAGE_CLATTER "Clatter"
#define LANGUAGE_MONKEY "Monkey"
#define LANGUAGE_VOX "Vox-pidgin"
#define LANGUAGE_CULT "Cult"
#define LANGUAGE_MOUSE "Mouse"
#define LANGUAGE_GOLEM "Golem"
#define LANGUAGE_SLIME "Slime"
#define LANGUAGE_MARTIAN "Martian"
#define LANGUAGE_INSECT "Insectoid"
#define LANGUAGE_DEATHSQUAD "Deathsquad"
#define LANGUAGE_CLOWN "Clown"
#define LANGUAGE_GRUE "Grue"

//#define SAY_DEBUG 1
#ifdef SAY_DEBUG
	#warn SOME ASSHOLE FORGOT TO COMMENT SAY_DEBUG BEFORE COMMITTING
	#define say_testing(a,x) to_chat(a, ("([__FILE__]:[__LINE__] say_testing) [x]"))
#else
	#define say_testing(a,x)
//	null << "[x][a]")
#endif

#define PATHING_DEBUG 0
#if PATHING_DEBUG == 1
#warn "Pathing debug is on. Don't forget to turn it off after you've done :)"
#define path_debug(text) to_chat(world, text)
#define debug_mulebots(text) to_chat(world, text)
#else
#define path_debug(text)
#define debug_mulebots(text)
#endif

#define BSQL_DEBUG_CONNECTION 0
#if BSQL_DEBUG_CONNECTION == 1
#warn "BSQL_DEBUG_CONNECTION MUST BE SET TO 0 BEFORE COMMITING."
#endif

//#define JUSTFUCKMYSHITUP 1
#ifdef JUSTFUCKMYSHITUP
#define writepanic(a) if(ticker && ticker.current_state >= 3 && world.cpu > 100) write_panic(a)
#warn IMA FUCK YOUR SHIT UP
var/proccalls = 1
//keep a list of last 10 proccalls maybe?
/proc/write_panic(a)
	set background = 1
	panicfile["[proccalls]"] << a
	if(++proccalls > 200)
		proccalls = 1

#else
	#define writepanic(a) null << a
#endif

//Default frequencies of signal based RC stuff, because comic and his magic numbers.
#define FREQ_DISPOSAL 1367


//Ore processing types for the ore processor
#define ORE_PROCESSING_GENERAL 1
#define ORE_PROCESSING_ALLOY 2

//SOUND CHANNELS (1 to 1024, OpenDream plays nothing on higher ones)
#define CHANNEL_RESERVABLE_MIN		1
#define CHANNEL_RESERVABLE_MAX		512
#define CHANNEL_MUS_RESERVABLE_MIN  513
#define CHANNEL_MUS_RESERVABLE_MAX  1014	// todo check if it even needs nearly this many
#define CHANNEL_STARMAN				1015
#define CHANNEL_CRITSOUNDS			1016
#define CHANNEL_TELEPHONES			1017
#define CHANNEL_WEATHER				1018
#define CHANNEL_MEDBOTS				1019
#define CHANNEL_BALLOON				1020
#define CHANNEL_GRUE				1021	//only ever used to allow the ambient grue sound to be made to stop playing
#define CHANNEL_LOBBY				1022
#define CHANNEL_AMBIENCE			1023
#define CHANNEL_ADMINMUSIC			1024

//incorporeal_move values
#define INCORPOREAL_DEACTIVATE	0
#define INCORPOREAL_GHOST		1
#define INCORPOREAL_ETHEREAL_IMPROVED 1.5
#define INCORPOREAL_ETHEREAL	2
#define GHOST_MOVEDELAY 1
#define ETHEREAL_IMPROVED_MOVEDELAY 1.5
#define ETHEREAL_MOVEDELAY 2


//MALFUNCTION FLAGS
#define COREFIRERESIST	(1)
#define HIGHRESCAMS 	(1<<1)
#define COREFORTIFY 	(1<<2)

//Mob sizes
#define SIZE_TINY	1 //Mice, lizards, borers, kittens - mostly things that can fit into a man's palm
#define SIZE_SMALL	2 //Monkeys, dionae, cats, dogs
#define SIZE_NORMAL	3 //Humanoids, robots, small slimes and most of the other animals
#define SIZE_BIG	4 //The AI, large slimes, wizard 'creatures', goliaths, hivebots
#define SIZE_HUGE	5 //Pine trees

#define ADIABATIC_EXPONENT		0.667	//This means something g-guys

//For mob/proc/show_message (code/modules/mob/mob.dm @ 248)
#define MESSAGE_SEE		1 //Visible message
#define MESSAGE_HEAR	2 //Hearable message

//Food flags. code/modules/reagents/reagent_containers/food/snacks.dm
#define FOOD_MEAT				(1)
#define FOOD_ANIMAL				(1<<1)
#define FOOD_SWEET				(1<<2)
#define FOOD_LIQUID				(1<<3)
#define FOOD_SKELETON_FRIENDLY 	(1<<4) //Can be eaten by skeletons
#define FOOD_LACTOSE			(1<<5) //Contains MILK
#define FOOD_DIPPABLE			(1<<6) //Can be dipped in non-empty open reagent containers

#define UTENSILE_FORK	1
#define UTENSILE_SPOON	2

//Grue defines
#define GRUE_LARVA 1
#define GRUE_JUVENILE 2
#define GRUE_ADULT 3
#define GRUE_WALLBREAK 3//Beings to eat before able to break walls
#define GRUE_RWALLBREAK 5 //Beings to eat before able to break reinforced walls
#define GRUE_DARK 0 //dark enough for healing
#define GRUE_DIM 1	//light level neither heals nor burns
#define GRUE_LIGHT 2//bright enough to burn
#define GRUE_DRAINLIGHT 1 //Channeling the drain light ability
/*
 *
 *
 * Logging define
 *
 *
 */
#define WARNING(MSG) world.log << "##WARNING: [MSG] in [__FILE__] at line [__LINE__] src: [src] usr: [usr]."
#define warning(msg) world.log << "## WARNING: [msg]"
#define testing(msg) world.log << "## TESTING: [msg]"
#define log_game(text) diary << html_decode("\[[time_stamp()]]GAME: [text]")

#define log_vote(text) diary << html_decode("\[[time_stamp()]]VOTE: [text]")

#define log_access(text) diary << html_decode("\[[time_stamp()]]ACCESS: [text]")

#define log_say(text) diary << html_decode("\[[time_stamp()]]SAY: [text]")

#define log_ooc(text) diary << html_decode("\[[time_stamp()]]OOC: [text]")

#define log_whisper(text) diary << html_decode("\[[time_stamp()]]WHISPER: [text]")

#define log_cultspeak(text) diary << html_decode("\[[time_stamp()]]CULT: [text]")

#define log_factionspeak(text) diary << html_decode("\[[time_stamp()]]FACTIONBROADCAST: [text]")

#define log_rolespeak(text) diary << html_decode("\[[time_stamp()]]ROLEMESSAGE: [text]")

#define log_emote(text) diary << html_decode("\[[time_stamp()]]EMOTE: [text]")

#define log_attack(text) diaryofmeanpeople << html_decode("\[[time_stamp()]]ATTACK: [text]")

#define log_adminsay(text) diary << html_decode("\[[time_stamp()]]ADMINSAY: [text]")

#define log_adminwarn(text) diary << html_decode("\[[time_stamp()]]ADMINWARN: [text]")

#define log_pda(text) diary << html_decode("\[[time_stamp()]]PDA: [text]")

#define log_rc(text) diary << html_decode("\[[time_stamp()]]RC: [text]")

#define log_blobspeak(text) diary << html_decode("\[[time_stamp()]]BLOB: [text]")
#define log_blobtelepathy(text) diary << html_decode("\[[time_stamp()]]BLOBTELE: [text]")

//OOC isbanned
#define oocban_isbanned(key) oocban_keylist.Find("[ckey(key)]")

#define paxban_isbanned(key) paxban_keylist.Find("[ckey(key)]")

//message modes. you're not supposed to mess with these.
#define MODE_HEADSET "headset"
#define MODE_ROBOT "robot"
#define MODE_R_HAND "right hand"
#define MODE_L_HAND "left hand"
#define MODE_INTERCOM "intercom"
#define MODE_BINARY "binary"
#define MODE_WHISPER "whisper"
#define MODE_SECURE_HEADSET "secure headset"
#define MODE_DEPARTMENT "department"
#define MODE_ALIEN "alientalk"
#define MODE_HOLOPAD "holopad"
#define MODE_CHANGELING "changeling"
#define MODE_CULTCHAT "cultchat"
#define MODE_ANCIENT "ancientchat"
#define MODE_MUSHROOM "sporechat"
#define MODE_BORER "borerchat"

//Hardcore mode stuff

#define STARVATION_MIN 60 //If you have less nutrition than this value, the hunger indicator starts flashing

#define STARVATION_NOTICE 45 //If you have more nutrition than this value, you get an occasional message reminding you that you're going to starve soon

#define STARVATION_WEAKNESS 20 //Otherwise, if you have more nutrition than this value, you occasionally become weak and receive minor damage

#define STARVATION_NEARDEATH 5 //Otherwise, if you have more nutrition than this value, you have seizures and occasionally receive damage

//If you have less nutrition than STARVATION_NEARDEATH, you start getting damage

#define STARVATION_OXY_DAMAGE 2.5
#define STARVATION_TOX_DAMAGE 2.5
#define STARVATION_BRAIN_DAMAGE 2.5

#define STARVATION_OXY_HEAL_RATE 1 //While starving, THIS much oxygen damage is restored per life tick (instead of the default 5)

// Disposals destinations.

#define DISP_DISPOSALS      "Disposals"
#define DISP_CARGO_BAY      "Cargo Bay"
#define DISP_QM_OFFICE      "QM Office"
#define DISP_ENGINEERING    "Engineering"
#define DISP_CE_OFFICE      "CE Office"
#define DISP_ATMOSPHERICS   "Atmospherics"
#define DISP_SECURITY       "Security"
#define DISP_HOS_OFFICE     "HoS Office"
#define DISP_WARDEN         "Warden"
#define DISP_DETECTIVE      "Detective"
#define DISP_IAA            "Internal Affairs"
#define DISP_MEDBAY         "Medbay"
#define DISP_CMO_OFFICE     "CMO Office"
#define DISP_CHEMISTRY      "Chemistry"
#define DISP_RESEARCH       "Research"
#define DISP_RD_OFFICE      "RD Office"
#define DISP_ROBOTICS       "Robotics"
#define DISP_HOP_OFFICE     "HoP Office"
#define DISP_LIBRARY        "Library"
#define DISP_CHAPEL         "Chapel"
#define DISP_THEATRE        "Theatre"
#define DISP_BAR            "Bar"
#define DISP_KITCHEN        "Kitchen"
#define DISP_HYDROPONICS    "Hydroponics"
#define DISP_JANITOR_CLOSET "Janitor Closet"
#define DISP_GENETICS       "Genetics"
#define DISP_TELECOMMS      "Telecomms"
#define DISP_MECHANICS      "Mechanics"
#define DISP_TELESCIENCE    "Telescience"

//Human attack types
#define NORMAL_ATTACK 0
#define ATTACK_BITE 1
#define ATTACK_KICK 2

//Special attack returns (for procs like kick_act and bite_act)
#define SPECIAL_ATTACK_SUCCESS 0
#define SPECIAL_ATTACK_CANCEL 1 //Default return for the procs; cancel the special attack and perform a normal click instead
#define SPECIAL_ATTACK_FAILED 2

// Defines for the map writer, moved here for reasons.
#define DMM_IGNORE_AREAS 	(1)
#define DMM_IGNORE_TURFS 	(1<<1)
#define DMM_IGNORE_OBJS 	(1<<2)
#define DMM_IGNORE_NPCS 	(1<<3)
#define DMM_IGNORE_PLAYERS 	(1<<4)
#define DMM_IGNORE_MOBS 	(DMM_IGNORE_NPCS|DMM_IGNORE_PLAYERS)

//Cancer defines for the scanners
#define CANCER_STAGE_BENIGN 1 //Not 100 % medically correct, but we'll assume benign cancer never fails to worsen. No effect, but can be detected before it fucks you up. Instant
#define CANCER_STAGE_SMALL_TUMOR 300 //Cancer starts to have small effects depending on what the affected limb is, generally inconclusive ones. 5 minutes
#define CANCER_STAGE_LARGE_TUMOR 600 //Cancer starts to have serious effects depending on what the affected limb is, generally obvious one, up to visible tumor growth. 15 minutes
#define CANCER_STAGE_METASTASIS 1200 //Cancer has maximal effects, growing out of control in the organ, and can start "colonizing" other organs very quickly, dooming the patient. 30 minutes

#define EVENT_OBJECT_INDEX "o"
#define EVENT_PROC_INDEX "p"

#define BOMBERMAN "bomberman"

// /proc/is_honorable() flags.
#define HONORABLE_BOMBERMAN  	(1<<18)//why are those so fucking large?
#define HONORABLE_HIGHLANDER 	(1<<19)
#define HONORABLE_NINJA      	(1<<20)
#define HONORABLE_NOGUNALLOWED	(1<<21)
#define HONORABLE_ALL       	(HONORABLE_BOMBERMAN|HONORABLE_HIGHLANDER|HONORABLE_NINJA|HONORABLE_NOGUNALLOWED)

#define SPELL_ANIMATION_TTL 2 MINUTES

//MERELY_HONORABLE means unable to use guns, VERY_HONORABLE means using a gun will blow up the hand
#define MERELY_HONORABLE 1
#define VERY_HONORABLE 2

//Grasp indexes
#define GRASP_RIGHT_HAND 1
#define GRASP_LEFT_HAND 2

#define GRASP_RIGHT_HAND_STR "1"
#define GRASP_LEFT_HAND_STR "2"

#define BLOB_CORE_PROPORTION 20

//Holomap filters
#define HOLOMAP_FILTER_DEATHSQUAD				(1)
#define HOLOMAP_FILTER_ERT						(1<<1)
#define HOLOMAP_FILTER_NUKEOPS					(1<<2)
#define HOLOMAP_FILTER_ELITESYNDICATE			(1<<3)
#define HOLOMAP_FILTER_VOX						(1<<4)
#define HOLOMAP_FILTER_STATIONMAP				(1<<5)
#define HOLOMAP_FILTER_STATIONMAP_STRATEGIC		(1<<6)//features markers over the captain's office, the armory, the SMES
#define HOLOMAP_FILTER_CULT						(1<<7)//bloodstone locators
#define HOLOMAP_FILTER_TAXI						(1<<8)//shuttles with have their original location displayed on station maps

#define HOLOMAP_AREACOLOR_COMMAND		"#447FC299"
#define HOLOMAP_AREACOLOR_SECURITY		"#AE121299"
#define HOLOMAP_AREACOLOR_MEDICAL		"#35803099"
#define HOLOMAP_AREACOLOR_SCIENCE		"#A154A699"
#define HOLOMAP_AREACOLOR_ENGINEERING	"#F1C23199"
#define HOLOMAP_AREACOLOR_CARGO			"#E06F0099"
#define HOLOMAP_AREACOLOR_HALLWAYS		"#FFFFFF66"
#define HOLOMAP_AREACOLOR_ARRIVALS		"#0000FFCC"
#define HOLOMAP_AREACOLOR_ESCAPE		"#FF0000CC"

#define HOLOMAP_EXTRA_STATIONMAP				"stationmapformatted"
#define HOLOMAP_EXTRA_STATIONMAP_STRATEGIC		"stationmapstrategic"
#define HOLOMAP_EXTRA_STATIONMAPAREAS			"stationareas"
#define HOLOMAP_EXTRA_STATIONMAPSMALL_NORTH		"stationmapsmallnorth"
#define HOLOMAP_EXTRA_STATIONMAPSMALL_SOUTH		"stationmapsmallsouth"
#define HOLOMAP_EXTRA_STATIONMAPSMALL_EAST		"stationmapsmalleast"
#define HOLOMAP_EXTRA_STATIONMAPSMALL_WEST		"stationmapsmallwest"
#define HOLOMAP_EXTRA_CULTMAP					"cultmap"
#define HOLOMAP_EXTRA_BHANGMAP					"bhangmap"
#define HOLOMAP_EXTRA_BHANGBASEMAP				"bhangbasemap"

#define HOLOMAP_MARKER_SMES					"smes"
#define HOLOMAP_MARKER_DISK					"diskspawn"
#define HOLOMAP_MARKER_SKIPJACK				"skipjack"
#define HOLOMAP_MARKER_SYNDISHUTTLE			"syndishuttle"
#define HOLOMAP_MARKER_TEARREALITY			"tearreality"
#define HOLOMAP_MARKER_BLOODSTONE			"bloodstone"
#define HOLOMAP_MARKER_OBSIDIAN_PILLAR		"obsidian_pillar"
#define HOLOMAP_MARKER_OBSIDIAN_PILLAR_ALT	"obsidian_pillar_alt"
#define HOLOMAP_MARKER_CULT_ALTAR			"altar"
#define HOLOMAP_MARKER_CULT_FORGE			"forge"
#define HOLOMAP_MARKER_CULT_SPIRE			"spire"
#define HOLOMAP_MARKER_CULT_ENTRANCE		"path_entrance"
#define HOLOMAP_MARKER_CULT_EXIT			"path_exit"
#define HOLOMAP_MARKER_CULT_RUNE			"rune"

#define HOLOMAP_DRAW_NORMAL		0
#define HOLOMAP_DRAW_FULL		1
#define HOLOMAP_DRAW_EMPTY		2
#define HOLOMAP_DRAW_PATH		3
#define HOLOMAP_DRAW_HALLWAY	4

#define HUMAN_DNA	1
#define XENO_DNA	2

// Buffer datatype flags.
#define DNA2_BUF_UI (1)
#define DNA2_BUF_UE (1<<1)
#define DNA2_BUF_SE (1<<2)

#define DEFAULT_BLOOD	"#A10808"
#define DEFAULT_FLESH	"#FFC896"
#define ALIEN_BLOOD		"#05EE05"
#define ALIEN_FLESH		"#34334B"
#define ROBOT_OIL		"#030303"
#define VOX_BLOOD		"#2299FC"
#define MUSHROOM_BLOOD	"#D3D3D3"
#define INSECT_BLOOD	"#EBECE6"
#define PALE_BLOOD		"#272727"//Seek Paleblood to transcend the hunt.
#define GHOUL_BLOOD		"#7FFF00"
#define GRUE_BLOOD		"#272728"
#define BLOB_MEAT		"#81EB00"

//Return values for /obj/machinery/proc/npc_tamper_act(mob/living/L)
#define NPC_TAMPER_ACT_FORGET 1 //Don't try to tamper with this again
#define NPC_TAMPER_ACT_NOMSG  2 //Don't produce a visible message

//Changing the order of these needlessly will break functionality of the client holding lists
#define NO_ANIMATION 		0
#define ITEM_ANIMATION 		1
#define PERSON_ANIMATION 	2

//For client preferences.
#define CREDITS_NEVER "Never"
#define CREDITS_ALWAYS "Always"
#define CREDITS_NO_RERUNS "No Reruns"
#define JINGLE_NEVER "Never"
#define JINGLE_CLASSIC "Classics"
#define JINGLE_ALL "All"

#define BEESPECIES_NORMAL	"bee"
#define BEESPECIES_VOX		"chill bug"
#define BEESPECIES_HORNET	"hornet"
#define BEESPECIES_BLOOD	"hell bug"

//mob/proc/is_pacified()
#define VIOLENCE_SILENT		0
#define VIOLENCE_DEFAULT	1
#define VIOLENCE_GUN		2

#define MAX_SHEET_STACK_AMOUNT	50

// Used to determine which HUD is in use
#define HUD_NONE 			0
#define HUD_MEDICAL 		1
#define HUD_SECURITY 		2
#define HUD_WAGE 			3
#define HUD_MESON 			4
#define HUD_ARRESTACCESS 	5

//Cyborg components
#define COMPONENT_BROKEN -1
#define COMPONENT_MISSING 0
#define COMPONENT_INSTALLED 1

//Glidesize
#define INERTIA_MOVEDELAY 5
#define PUSH_SWAP_GLIDE_DELAY 2
#define FRACTIONAL_GLIDESIZES 1
#ifdef FRACTIONAL_GLIDESIZES
#define DELAY2GLIDESIZE(delay) (WORLD_ICON_SIZE / max(Ceiling(delay / world.tick_lag), 1))
#else
#define DELAY2GLIDESIZE(delay) (Ceiling(WORLD_ICON_SIZE / max(Ceiling(delay / world.tick_lag), 1)))
#endif

//Custom vending machines
#define CUSTOM_VENDING_MAX_SLOGAN_LENGTH	50
#define CUSTOM_VENDING_MAX_NAME_LENGTH	25
#define CUSTOM_VENDING_MAX_SLOGANS	5

#define MACHINE "machine"
#define MACHINE_SMALL "small machine"
#define COMPUTER "computer"
#define EMBEDDED_CONTROLLER "embedded controller"
#define OTHER "non-standard" //has to be named this so it shows up in the message in a way that makes sense
#define MACHINE_REINFORCED "reinforced machine"

// Bedsheet altering
#define PLAIDPATTERN_INCOMPATIBLE	0
#define PLAIDPATTERN_TO_PLAID		1
#define PLAIDPATTERN_TO_NOT_PLAID	2

// How many times to retry winset()ing window parameters before giving up
#define WINSET_MAX_ATTEMPTS 10

// E-Sports teams
#define ESPORTS_CULTISTS "Team Geometer"
#define ESPORTS_SECURITY "Team Security"

#define DNA_SE_LENGTH 61

#define VOX_SHAPED "Vox","Skeletal Vox"
#define GREY_SHAPED "Grey"
#define UNATHI_SHAPED "Unathi"
#define SKRELL_SHAPED "Skrell"
#define TAJARAN_SHAPED "Tajaran"
#define PLASMAMAN_SHAPED "Plasmaman"
#define UNDEAD_SHAPED "Skellington","Undead","Plasmaman"
#define MUSHROOM_SHAPED "Mushroom"
#define INSECT_SHAPED "Insectoid"

#define FIRE_DAMAGE_MODIFIER 0.0215 //Higher values result in more external fire damage to the skin (default 0.0215)
#define AIR_DAMAGE_MODIFIER 2.025 //More means less damage from hot air scalding lungs, less = more damage. (default 2.025)

	//Don't set this very much higher then 1024 unless you like inviting people in to dos your server with message spam
#define MAX_MESSAGE_LEN 1024
#define MAX_PAPER_MESSAGE_LEN 3072
#define MAX_BOOK_MESSAGE_LEN 9216
#define MAX_NAME_LEN 52
#define MAX_BROADCAST_LEN		512

#define shuttle_time_in_station 1800 // 3 minutes in the station
#define shuttle_time_to_arrive 6000 // 10 minutes to arrive

// ECONOMY
// Account default values
#define DEPARTMENT_START_FUNDS 500
#define DEPARTMENT_START_WAGE 100
#define CYBORG_LATEJOIN_FEE 500

//Staff of change
#define SOC_CHANGETYPE_COOLDOWN 2 MINUTES
#define SOC_MONKEY "Primate"
#define SOC_MARTIAN "Martian"
#define SOC_CYBORG "Robot"
#define SOC_MOMMI "MoMMI"
#define SOC_SLIME "Slime"
#define SOC_XENO "Xenomorph"
#define SOC_HUMAN "Human"
#define SOC_CATBEAST "Furry"
#define SOC_FRANKENSTEIN "Frankenstein"

var/list/available_staff_transforms = list(
	SOC_MONKEY,SOC_MARTIAN,
	SOC_CYBORG,
	SOC_SLIME,
	SOC_XENO,
	SOC_HUMAN,
	SOC_CATBEAST,
	SOC_FRANKENSTEIN
	)

#define CARD_CAPTURE_SUCCESS 0 // Successful charge
#define CARD_CAPTURE_FAILURE_GENERAL 1 // General error
#define CARD_CAPTURE_FAILURE_NOT_ENOUGH_FUNDS 2 // Not enough funds in the account.
#define CARD_CAPTURE_ACCOUNT_DISABLED 3 // Account locked.
#define CARD_CAPTURE_ACCOUNT_DISABLED_MERCHANT 4 // Destination account disabled.
#define CARD_CAPTURE_FAILURE_BAD_ACCOUNT_PIN_COMBO 5 // Bad account/pin combo
#define CARD_CAPTURE_FAILURE_SECURITY_LEVEL 6 // Security level didn't allow current authorization or another exception occurred
#define CARD_CAPTURE_FAILURE_USER_CANCELED 7 // The user canceled the transaction
#define CARD_CAPTURE_FAILURE_NO_DESTINATION 8 // There was no linked account to send funds to.
#define CARD_CAPTURE_FAILURE_NO_CONNECTION 9 // Account database not available.

#define BANK_SECURITY_EXPLANATION {"Choose your bank account security level.
Vendors will try to subtract from your virtual wallet if possible.
If you're too broke, they'll try to access your bank account directly.
This setting decides how much info you have to enter to allow for that.
Zero; Only your account number is required to deduct funds.
One; Your account number and PIN are required.
Two; Your ID card, account number and PIN are required.
You can change this mid-game at an ATM."}

/proc/bank_security_num2text(var/num)
	switch(num)
		if(0)
			return "Zero"
		if(1)
			return "One"
		if(2)
			return "Two"
		else
			return "OUT OF RANGE"

var/list/bank_security_text2num_associative = list(
	"Zero" = 0,
	"One" = 1,
	"Two" = 2
) // Can't use a zero. Throws a fit about out of bounds indices if you do.
// Also if you add more security levels, please also update the above BANK_SECURITY_EXPLANATION

var/list/weekend_days = list("Friday", "Saturday", "Sunday")
#define IS_WEEKEND (weekend_days.Find(time2text(world.timeofday, "Day")))

#define RECOMMENDED_CLIENT_FPS 100

// /datum/reagent/var/sport
#define SPORTINESS_NONE 1
#define SPORTINESS_SUGAR 1.5
#define SPORTINESS_SPORTS_DRINK 5

//Luck-related defines

//Flags for item luckiness:
#define LUCKINESS_WHEN_HELD (1<<0) //The item confers (un)luck when held in the hand. Also includes surgically implanted items.
#define LUCKINESS_WHEN_WORN (1<<1)	//The item confers (un)luck when worn in an inventory slot other than the hands.
#define LUCKINESS_WHEN_HELD_RECURSIVE (1<<2) //The item confers (un)luck when held in the hand directly or inside something else being held in the hand.
#define LUCKINESS_WHEN_WORN_RECURSIVE (1<<3) //The item confers (un)luck when worn or inside something else being worn, but not held in the hand.
#define LUCKINESS_WHEN_GENERAL (LUCKINESS_WHEN_HELD | LUCKINESS_WHEN_WORN) //The item confers (un)luck when directly held in the hand or worn in an inventory slot.
#define LUCKINESS_WHEN_GENERAL_RECURSIVE (LUCKINESS_WHEN_HELD_RECURSIVE | LUCKINESS_WHEN_WORN_RECURSIVE) //The item confers (un)luck when held in the hand or worn directly, or inside something else being held in the hand or worn.

#define LUCKINESS_DRAINFACTOR 0.998 //Multiplied by a mob's temporary luckiness every Life() tick. The greater the magnitude of temporary luckiness, the faster it drains.

//Coin-related defines
#define COIN_HEADS "heads-up."
#define COIN_TAILS "tails-up."
#define COIN_SIDE "on the side!"

//Muzzles
#define MUZZLE_SOFT 1	//Muzzle causes muffled speech.
#define MUZZLE_HARD	2	//Muzzle prevents speech.

//Cooking vessel-selective cookability of recipes
#define COOKABLE_WITH_MICROWAVE (1<<0)
#define COOKABLE_WITH_PAN (1<<1)
#define COOKABLE_WITH_MIXING (1<<2) //For things like salads and ice cream that don't require heat to cook (when mixing bowls are implemented, for now this is just used to not heat those recipes when they're made in a microwave).
#define COOKABLE_WITH_HEAT (COOKABLE_WITH_MICROWAVE | COOKABLE_WITH_PAN)
#define COOKABLE_WITH_ALL ALL

//Flags for the contents of a cooking vessel
#define COOKVESSEL_CONTAINS_REAGENTS (1<<0) //The cooking vessel contains reagents
#define COOKVESSEL_CONTAINS_CONTENTS (1<<1)	//The cooking vessel contains non-reagent contents (eg. items)

//Cooking-related temperatures
#define FRIDGETEMP_FREEZER	 (T0C - 40)
#define FRIDGETEMP_FROZEN	 (T0C - 20)//because freezers at room temperature actually hold items at -20°C, so we can apply that to meatvend items
#define FRIDGETEMP_DEFAULT	 (T0C + 4)
#define STEAMTEMP	 (T0C + 50)
#define COOKTEMP_READY	 (T0C + 100) //The minimal temperature at which items come out of a frying pan, enables food to visibly steam. After a few seconds it's fully safe to eat.
#define COOKTEMP_DEFAULT (T0C + 316) //Default cooking temperature, around 600 F
#define COOKTEMP_EMAGGED (T0C + 8000000)
#define COOKTEMP_HUMANSAFE (BODYTEMP_HEAT_DAMAGE_LIMIT - 1) //Human-safe temperature for cooked food, 1 degree less than the threshold for burning a human.

//Cleaning
#define CLEANLINESS_WATER			1
#define CLEANLINESS_SPACECLEANER	2
#define CLEANLINESS_BLEACH			3

//Paint Luminosity
#define PAINTLIGHT_NONE		0	//regular paint
#define PAINTLIGHT_LIMITED	1	//radium, lights up on canvas, limited color mixing
#define PAINTLIGHT_FULL		2	//nano paint, lights up floors as well

//Candles on snacks
#define CANDLES_NONE 0
#define CANDLES_UNLIT 1
#define CANDLES_LIT 2

#define MINDUI_FLAG_PROCESSING	(1)
#define MINDUI_FLAG_TOOLTIP		(1<<1)
#define MINDUI_FLAG_FAST_PROCESSING	(1<<2)

#define MINDUI_MAX_CULT_SLOTS	14

// Data-driven mind UIs, see code/_onclick/mindUI/_mindUI_schema.dm
#define MIND_UI_SCHEMA_DIR "code/_onclick/mindUI/schemas/"
#define MIND_UI_SCHEMA_VERSION 1
#define MIND_UI_SCHEMA_MAX_ELEMENTS 1000	// most elements a single UI tree can build from schemas, repeats included
#define MIND_UI_SCHEMA_MAX_DEPTH 8			// most levels of nested children
#define MIND_UI_SCHEMA_DEFAULT_REPEAT 50
#define MIND_UI_SCHEMA_MAX_REPEAT 100

#define ECLIPSE_NOT_YET	0
#define ECLIPSE_ONGOING	1
#define ECLIPSE_OVER	2

#define HEX_MODE_ROAMING 0
#define HEX_MODE_GUARD	 1
#define HEX_MODE_ESCORT	 2

//Druggy overlay time to fade in/out
#define DRUGGY_ALPHA		(min(255, 75 + (3 * druggy)))
#define DRUGGY_FADE_IN		(40)
#define DRUGGY_FADE_OUT		(80)

//Particles system defines
#define PS_STEAM			"Steam"
#define PS_SMOKE			"Smoke"
#define PS_TEAR_REALITY		"Tear Reality"
#define PS_CANDLE			"Candle"
#define PS_CANDLE2			"Candle2"
#define PS_CULT_GAUGE		"Cult Gauge"
#define PS_CULT_SMOKE		"Cult Smoke"
#define PS_CULT_SMOKE2		"Cult Smoke2"
#define PS_CULT_SMOKE_BOX	"Cult Smoke Box"
#define PS_PILLAR_BEACON	"Pillar Beacon"
#define PS_OCCULT_TEST_LARGE "Occult Test Large"
#define PS_OCCULT_TEST_SMALL "Occult Test Small"
#define PS_CULT_HALO		"Cult Halo"
#define PS_SPACE_RUNES		"Space Runes"
#define PS_NARSIEHASRISEN1	"Nar-SieHasRisen1"
#define PS_NARSIEHASRISEN2	"Nar-SieHasRisen2"
#define PS_NARSIEHASRISEN3	"Nar-SieHasRisen3"
#define PS_ZAS_DUST			"ZAS Dust"
#define PS_DANDELIONS		"Dandelions"
#define PS_CROSS_DUST		"Cross Dust"
#define PS_CROSS_ORB		"Cross Orb"
#define PS_SACRED_FLAME		"Sacred Flame"
#define PS_SACRED_FLAME2	"Sacred Flame2"
#define PS_BIBLE_PAGE		"Bible Page"
#define PS_SHADOW_SMOKE		"Shadow Smoke"
#define PS_SHADOW_SMOKE2	"Shadow Smoke2"
#define PS_GAS_VENT			"Gas Vent"
#define PS_CIG_SMOKE		"Cig Smoke"

//Particles variable defines
#define PVAR_SPAWNING	"spawning"
#define PVAR_COUNT		"count"
#define PVAR_POSITION	"position"
#define PVAR_VELOCITY	"velocity"
#define PVAR_ICON_STATE	"icon_state"
#define PVAR_COLOR		"color"
#define PVAR_SCALE		"scale"
#define PVAR_PLANE		"plane"
#define PVAR_LAYER		"layer"
#define PVAR_PIXEL_X	"pixel_x"
#define PVAR_PIXEL_Y	"pixel_y"
#define PVAR_LIFESPAN	"lifespan"
#define PVAR_FADE		"fade"
#define PVAR_DRIFT		"drift"

#define ZAS_DUST_TURFS_PER_TICK	20

#define LOBBY_TICKING_STOPPED 	0
#define LOBBY_TICKING 			1
#define LOBBY_TICKING_RESTARTED 2

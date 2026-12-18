#define ANIMAL_BEHAVIOR_PREDATORY	(1<<0)	//if we will attack other mobs
#define ANIMAL_BEHAVIOR_TERRITORIAL	(1<<1)	//if we attack when approached
#define ANIMAL_BEHAVIOR_PACK_DYNAMICS	(1<<2)	//if we stay by others of our kind
#define ANIMAL_BEHAVIOR_AVOID_PRED	(1<<3)	//avoid predatory animals, not counting our own kind, of course.
#define ANIMAL_BEHAVIOR_RETALIATE	(1<<4)	//if we are attacked, we fight back.
#define ANIMAL_BEHAVIOR_DESTRUCTIVE	(1<<5)	//destroy objects in the environment. you'll probably want big bad animals to have this flag (eg, bears)
#define ANIMAL_BEHAVIOR_AVOID_CAPTURE	(1<<6) //try to escape containment (lockers, chairs). also see above.
#define ANIMAL_BEHAVIOR_UNDESIRABLE	(1<<7) //if predators should avoid us for whatever reason. not a hard stance, but it'll tilt the scale. eg, a creature which is poisonous.

#define ANIMAL_HERBIVORE	(1<<0)	//we can eat plants
#define ANIMAL_CARNIVORE	(1<<1)	//we can eat meat. combine with ANIMAL_HERBIVORE for an omnivore. you also need ANIMAL_BEHAVIOR_PREDATORY if you want it to hunt, otherwise it's just an opportunistic carnivore.
#define ANIMAL_FRUGIVORE	(1<<2 ) //fruits (jungle berry bushes). implied with HERBIVORE, but can be used on its own.

#define ANIMAL_FLAG_NEVER_STARVE	(1<<0)
#define ANIMAL_FLAG_NEVER_ROT	(1<<1)
#define ANIMAL_FLAG_IMMORTAL	ANIMAL_FLAG_NEVER_STARVE

#define ANIMAL_FOODPRIORITY_CANNIBAL -5	//she rips out my bones just like i'm an animal
#define ANIMAL_FOODPRIORITY_PRECOOKED 5	//why would you eat a plant when you could eat a tasty donut or burger?
#define ANIMAL_FOODPRIORITY_PLANTS 1	//omnivores prefer not picking a fight. mildly, because we still want some action
#define ANIMAL_FOODPRIORITY_CORPSES 3	//no need to beat a dead horse. we should be eating it instead.
#define ANIMAL_FOODPRIORITY_SIZEDIFF_LARGER -4	//bigger=more dangerous, right?
#define ANIMAL_FOODPRIORITY_SIZEDIFF_SMALLER -2	//prefer bigger meals
#define ANIMAL_FOODPRIORITY_UNDESIRABLE -5	//poison... poison... tasty fish!

#define ANIMAL_STATE_IDLE 0	//hanging around.
#define ANIMAL_STATE_HUNTING 1	//when we hongry
#define ANIMAL_STATE_DEFENDING 2	//from territorial
#define ANIMAL_STATE_ATTACKING 3	//from retaliation
#define ANIMAL_STATE_FLEEING 4	//oh SHIT
#define ANIMAL_STATE_SPECIAL 6 //for special behaviors for the mob to do

/mob/living/simple_animal/complex
	size=0
	icon='icons/mob/animal.dmi'
	can_butcher=TRUE
	meat_type = /obj/item/weapon/reagent_containers/food/snacks/meat
	var/armor=list(melee=0,bullet=0,laser=0,energy=0,bomb=0,bio=0,rad=0)
	var/behavior_flags=0
	nutrition = 50
	var/max_food = 50
	var/food_per_tick = 0.0005 //how much of max_food should be deducted from food per tick. This number gives us about 4000 seconds until we starve
	var/food_flags = 0
	var/animal_flags = 0
	/// Long-lived targets kept between planning ticks, one per tree branch.
	var/atom/target = null
	var/atom/food_target = null
	var/atom/revenge_target = null
	/// Deciseconds the revenge leaf has spent on the current target (subtype
	/// flavor), counted like the old ticks_this_state: from the second pass on.
	var/revenge_time = 0
	var/atom/trespass_target = null
	var/atom/flee_target = null
	/// Bespoke subtype flavor (parrot perch, capybara rest, dinosaur stomp) runs
	/// through the special branch. This is not a state machine: the leaf owns the
	/// whole behavior while the flag is set.
	var/special_mode = FALSE
	var/turf/territory=null //turf location
	environment_smash_flags = 0xFFFFFF
	var/movespeed=5 //lower=faster.
	var/kin_check_type_path=null //for mobs with many subtypes. set to the parent mob type. leave null if not needed
	var/petable=FALSE
	var/lastmate=0
	var/matingcooldown=60 //2 minutes
	var/max_local_population=5 //to prevent total overpopulation
	var/healthregen=0.01
	var/lasthealth=0.0
	var/ticks_dead=0
	
	/// view(src,7), built on demand by get_objects_in_view() and reused for at
	/// most AI_ACTION_INTERVAL (the old Life() rebuilt it every 2 s tick).
	var/list/cache_objects_in_view = null
	/// world.time cache_objects_in_view was built.
	var/cache_objects_in_view_at = 0


/mob/living/simple_animal/complex/New(var/loc)
	..()
	nutrition = rand(ceil(max_food*0.75),max_food)
	gender="female"
	if(prob(50))
		gender="male"
	territory=locate(x,y,z) //store turf where we were born/created
	// The legacy complex animal took its random wander step every 2 s in every
	// state (idle, hunting, mid-fight), right before it acted. That step is part
	// of how often it lands an attack and how far it roams, so the leaves take it
	// through ai_action_due() instead of the controller's idle wander root.
	set_ai_tree(bt_complex_tree(), wander_root = FALSE)

/mob/living/simple_animal/complex/Destroy()
	territory=null
	cache_objects_in_view=null
	target=null
	..()


/// Only emote and talk while a player is nearby: a mob with a client in
/// range(src,16), the old cached list. range() holds the mobs standing on the
/// turfs within 16 tiles of the animal's turf (ghosts included, not mobs inside
/// lockers or on other z levels), so walking the clients answers the same
/// without building a 33x33 list. An animal that is not on a turf itself keeps
/// the old range() scan.
/mob/living/simple_animal/complex/proc/allow_msg()
	if(!isturf(loc))
		for(var/mob/m in range(src,16))
			if(m.client)
				return TRUE
		return FALSE
	for(var/client/C in clients)
		if(player_mob_near(C.mob))
			return TRUE
	return FALSE

/// For allow_msg(): TRUE when `M` would be in range(src,16) of this animal,
/// which is on a turf: M stands on a turf of the same z within 16 tiles.
/mob/living/simple_animal/complex/proc/player_mob_near(mob/M)
	return M && isturf(M.loc) && M.z == z && get_dist(src, M) <= 16

/// view(src,7) for the tree and the idle flavour: built when a reader first
/// asks and reused for AI_ACTION_INTERVAL, so no reader sees a list older than
/// the old Life() refresh allowed and no pass builds it twice.
/mob/living/simple_animal/complex/proc/get_objects_in_view()
	if(isnull(cache_objects_in_view) || world.time >= cache_objects_in_view_at + AI_ACTION_INTERVAL)
		cache_objects_in_view = view(src,7)
		cache_objects_in_view_at = world.time
	return cache_objects_in_view

/// Replaces the surroundings list (the unit tests inject what the animal sees).
/mob/living/simple_animal/complex/proc/set_objects_in_view(list/seen)
	cache_objects_in_view = seen
	cache_objects_in_view_at = world.time

/mob/living/simple_animal/complex/emote(act, m_type = null, message = null, ignore_status = FALSE, var/arguments)
	if(allow_msg())
		return ..()
	return null
	
/mob/living/simple_animal/complex/say(message, var/datum/language/speaking, var/atom/movable/radio=src, var/class)
	if(allow_msg())
		return ..()
	return null

/mob/living/simple_animal/complex/update_icon()
	..()
	icon_state=icon_living
	if (stat==DEAD)
		icon_state=icon_dead


/mob/living/simple_animal/complex/examine()
	..()
	if(!(animal_flags & ANIMAL_FLAG_NEVER_ROT))
		if(ticks_dead>=150)
			to_chat(usr,"<span class='notice'>The body is looking a bit stale.</span>")
		else if(ticks_dead>=75)
			to_chat(usr,"<span class='danger'>The body looks on the verge of rotting.</span>")


/mob/living/simple_animal/complex/proc/death_logic() //this exists because SOMEHOW a mob died without calling death() and i have no idea how that happened and could not replicate the bug, so this exists to prevent them remaining in their attacking state postmortem
	ticks_dead++
	if(!(animal_flags & ANIMAL_FLAG_NEVER_ROT))
		if(ticks_dead==75)
			visible_message("Bugs start flying around <b>\the [src]</b>'s corpse.")
		if(ticks_dead==150)
			visible_message("<b>\The [src]</b>'s corpse starts to smell...")
		if(ticks_dead>150) //5 minute delay
			if(prob(10))
				visible_message("<b>\The [src]</b>'s corpse rots away into nothing...")
				qdel(src)
	ai_stop_moving()
	food_target = null
	revenge_target = null
	trespass_target = null
	flee_target = null
	target = null

/mob/living/simple_animal/complex/Life()
	update_icon()
	if(stat == DEAD)
		death_logic()
		return 0
	if(!..())
		return 0
	ticks_dead=0

	reagents?.metabolize(src)

	// Hunger waits while the tree is not being passed (SSai_controllers skips z
	// levels nobody is on): an animal that cannot look for food must not starve
	// meanwhile.
	var/hungers = !ai_controller?.is_stalled()
	if(hungers)
		nutrition-=max_food*food_per_tick

	if(lasthealth<=health && health<maxHealth)
		health=min(maxHealth,health+maxHealth*healthregen)
		if(hungers)
			nutrition-=max_food*food_per_tick*0.25 //use extra food when regaining health
	lasthealth=health

	if(hungers && nutrition<0 && !(animal_flags&ANIMAL_FLAG_NEVER_STARVE) && prob(20) )
		emote("deathgasp")
		health=0
	if(health<=0 && stat != DEAD)
		death()
		return 0

	// The decision layer is bt_complex_tree(), whose leaves run on every controller tick.

	return 1

// ---------------------------------------------------------------------------
// Tree action bodies. The tree owns the decision order; these procs own the
// per-branch targets and the flavor that used to live in the state machine.
// ---------------------------------------------------------------------------

/// Picks the best ranked food source using the legacy hunger thresholds.
/mob/living/simple_animal/complex/proc/pick_food_target()
	var/list/possible = rank_foodsources(get_food())
	var/list/pickfrom = list()
	var/highestprio = -999999
	if(nutrition > max_food * 0.2) //avoid disliked targets, unless we are really desperate for food.
		highestprio = 0
	else if(nutrition > max_food * 0.05)
		highestprio = -4
	for(var/atom/A in possible)
		var/rank = possible[A]
		if(rank > highestprio)
			pickfrom = list(A)
			highestprio = rank
		else if(rank == highestprio)
			pickfrom += A
	return pickfrom.len ? pick(pickfrom) : null

/// Attacks once per AI_ACTION_INTERVAL (2 s), on the pass that interval comes
/// due, right after its wander step: an animal that has just stepped away from
/// its victim walks back instead of attacking, as with the old Life(). A mob
/// attack has no cooldown of its own; an object attack goes through
/// UnarmedAttack(), whose 2 s attack delay already paces it.
/mob/living/simple_animal/complex/proc/paced_attack(atom/victim, seconds_per_tick)
	if(ismob(victim) && !ai_action_due(seconds_per_tick))
		square_up(victim)
		return FALSE
	return attack(victim)

/// The old state ticks walked with walk_to(src, target, 0, movespeed), a walk
/// to the target's own tile that kept running between ticks: an animal a wander
/// step had left diagonal to its target slid to a side of it before its next
/// tick. From a side, the next random step leaves reach one time in four; from
/// a corner, two in four. Taking that slide (one step, between the 2 s actions)
/// keeps the old share of attacks that land.
/mob/living/simple_animal/complex/proc/square_up(atom/targ)
	if(!targ || get_dist(src, targ) != 1 || !isturf(loc) || !canmove)
		return
	var/direction = get_dir(src, targ)
	if(!(direction & (direction - 1))) // already on a side
		return
	for(var/side in shuffle(list(direction & (NORTH|SOUTH), direction & (EAST|WEST))))
		var/turf/from = loc
		Move(get_step(src, side), side)
		if(loc != from)
			return

/// Idle flavor: sounds, territory drift and a slow wander, run on every pass.
/// The sounds roll their chance per 2 s; the wander goal and the territory drift
/// change once every 2 s (AI_ACTION_INTERVAL), as with the old idle state.
/// Subtypes extend this (crocodile water, wild capybara rest, parrot perch,
/// dinosaur stomp).
/mob/living/simple_animal/complex/proc/complex_idle_action(seconds_per_tick)
	get_idle_sounds(seconds_per_tick)

	if(!ai_action_due(seconds_per_tick))
		return

	if(behavior_flags & ANIMAL_BEHAVIOR_TERRITORIAL && territory)
		ai_roam_to(locate(territory.x+rand(-3,3),territory.y+rand(-3,3),territory.z))
	else
		ai_roam_to(locate(x+rand(-3,3),y+rand(-3,3),z))

	if(territory) //randomly move the territory
		if(behavior_flags & ANIMAL_BEHAVIOR_PACK_DYNAMICS) //move our territory closer to pack members
			var/list/mob/living/simple_animal/complex/members=list()
			for(var/mob/living/simple_animal/complex/M in get_objects_in_view())
				if(is_kin(M))
					members+=M
			if(members.len)
				var/mob/living/simple_animal/complex/M = pick(members) //pick a random member to move territory towards
				var/traversedir = get_dir(territory,M.territory)
				for(var/i=0,i<4,i++) //4 steps ensures that we will overshoot regularly, which adds a bit of random flavor to the pack position
					var/turf/T=get_step(M.territory,traversedir)
					if(T)
						territory =T
		else //just random movment
			territory=locate(territory.x+rand(-4,4),territory.y+rand(-4,4),territory.z)

/// Bespoke subtype flavor. Runs only while special_mode is set; the subtype clears
/// the flag when its action is done. Runs on every pass: chances are rolled per
/// 2 s with SPT_PROB_PER() and once-per-2-seconds actions use ai_action_due().
/mob/living/simple_animal/complex/proc/complex_special_action(seconds_per_tick)
	special_mode = FALSE
	return FALSE

/// Rally pack members onto a hunt target without turning it into retaliation.
/mob/living/simple_animal/complex/proc/rally_hunt(atom/victim)
	if(!(behavior_flags & ANIMAL_BEHAVIOR_PACK_DYNAMICS))
		return
	if(!istype(victim, /mob/living))
		return
	var/mob/living/T = victim
	if(T.stat == DEAD)
		return
	for(var/mob/living/simple_animal/complex/M in get_objects_in_view())
		if(is_kin(M) && !M.is_kin(victim) && !M.food_target)
			M.food_target = victim
			M.ai_controller?.wake()

/// Called by the flee leaf on every controller pass, with the time that passed.
/// Returning TRUE means "forgiven/stop".
/mob/living/simple_animal/complex/proc/complex_flee_tick(seconds_per_tick)
	return FALSE

/// Called by the revenge leaf on every controller pass, with the time that
/// passed; revenge_time holds how long the fight has lasted. Returning TRUE gives
/// up the target.
/mob/living/simple_animal/complex/proc/complex_revenge_tick(seconds_per_tick)
	return FALSE


//checks our target variable and returns if it's valid.
/mob/living/simple_animal/complex/proc/verify_target(var/atom/targ,var/max_distance=-1,var/allow_dead=FALSE)
	if(!targ)
		return FALSE
	if(max_distance>=0)
		if(get_dist(src,targ)>max_distance)
			return FALSE
	if(targ.z!=src.z)
		return FALSE
	if(!allow_dead && istype(targ,/mob/living))
		var/mob/living/M = targ
		if(M.stat==DEAD)
			return FALSE
	return TRUE

/mob/living/simple_animal/complex/proc/abort_target()
	target=null
	ai_stop_moving()

/// Moves a complex animal through the controller's movement ticker instead of the
/// legacy walk_to(). Returns TRUE when a path is (or already was) in flight.
/mob/living/simple_animal/complex/proc/ai_move_to(atom/destination, max_distance = 30)
	if(!destination)
		return FALSE
	var/datum/ai_controller/controller = ai_controller
	if(!controller || !controller.ai_movement)
		return FALSE
	if(!controller.ai_movement.needs_repath(controller, destination))
		return TRUE
	return controller.ai_movement.start_moving_towards(controller, destination, max_distance)

/// Complex animals schedule their own idle passes: see ai_idle_next_pass().
/mob/living/simple_animal/complex/ai_custom_idle_schedule()
	return TRUE

/// An animal whose pass ended in the idle branch (no revenge, food, trespasser
/// or threat, no special state, not trapped or inside something it escapes
/// from) has nothing to decide before its next 2 s action: the movement ticker
/// walks its roam path. Its next pass is when that action comes due (what
/// ai_action_interval has left; the pass at or after it, AI_PASS_SLACK), and the
/// 2 s hunger/territory/fear polls are moved onto that same pass so none of them
/// loses a poll and there is still one pass per 2 s. Anything that hands it
/// something to do in between calls wake() (aggro_drawn(), the damage handlers,
/// beartrap_act(), rally_hunt()).
/mob/living/simple_animal/complex/ai_idle_next_pass(datum/ai_controller/controller)
	if(stat || revenge_target || food_target || trespass_target || flee_target || special_mode)
		return 0
	if(locked_to || !isturf(loc) || !ai_action_interval)
		return 0
	var/action_due = world.time + max(0, AI_ACTION_INTERVAL - ai_action_interval.banked)
	for(var/datum/bt_node/decorator/complex_interrupt/watch in controller.polling_observers)
		if(watch.polling_rate && watch.last_poll_time + watch.polling_rate > action_due)
			watch.last_poll_time = action_due - watch.polling_rate
	return action_due + AI_PASS_SLACK

/// Walks to a random roam goal (idle wander, territory drift, a hungry animal
/// with no food in sight, the crocodile's water), as the old walk_to(src, goal,
/// 0, movespeed) did: onto the goal, next to it when nothing can stand on it,
/// and as far towards it as the ground allows when it is out of reach (see
/// /datum/ai_movement/basic/start_moving_towards(), roam). Chases to real
/// targets keep ai_move_to().
/mob/living/simple_animal/complex/proc/ai_roam_to(turf/destination)
	if(!destination)
		return FALSE
	var/datum/ai_controller/controller = ai_controller
	if(!controller || !controller.ai_movement)
		return FALSE
	if(!controller.ai_movement.needs_repath(controller, destination))
		return TRUE
	var/datum/ai_movement/basic/movement = controller.ai_movement
	if(!istype(movement))
		return controller.ai_movement.start_moving_towards(controller, destination)
	return movement.start_moving_towards(controller, destination, roam = TRUE)

/// Stops both the tree movement and any bespoke legacy walk a subtype started.
/mob/living/simple_animal/complex/proc/ai_stop_moving()
	if(ai_controller?.ai_movement)
		ai_controller.ai_movement.stop_moving_towards(ai_controller)
	walk(src, 0)

/mob/living/simple_animal/complex/proc/is_kin(var/mob/target)
	if(target.faction == src.faction && src.faction!="neutral")
		return TRUE
	if(kin_check_type_path)
		if(istype(target,kin_check_type_path))
			return TRUE
	else
		return target.type==src.type
	return FALSE

//return a list of valid salad
/mob/living/simple_animal/complex/proc/get_food()
	var/list/foodsources=list()
	if(food_flags & ANIMAL_HERBIVORE)
		for(var/obj/structure/flora/A in get_objects_in_view())
			if(!istype(A,/obj/structure/flora/tree) && !istype(A,/obj/structure/flora/rock))
				foodsources+=A
	
	else if(food_flags & ANIMAL_FRUGIVORE)
		for(var/obj/structure/flora/jungle_berries/A in get_objects_in_view())
			if(A.hasberries)
				foodsources+=A
	
	if(food_flags & ANIMAL_CARNIVORE)
		for(var/obj/item/organ/A in get_objects_in_view())
			if(!istype(A,/obj/item/organ/external/head) && !istype(A,/obj/item/organ/internal/brain)) //we don't want to round remove people
				foodsources+=A 
		if((behavior_flags & ANIMAL_BEHAVIOR_PREDATORY) && !is_pacified())
			for(var/mob/living/A in get_objects_in_view())
				if(A.stat!=DEAD && A!=src)
					foodsources+=A 
	
	for(var/obj/item/weapon/reagent_containers/food/snacks/A in get_objects_in_view()) //no easy way to check if it's meat. oh well.
		foodsources+=A
	
	return foodsources

//take the list from get_food, and create an associated list ranking our affinity for them
/mob/living/simple_animal/complex/proc/rank_foodsources(var/list/sources)
	var/list/out=list() //associate list time!!!!!!!!!! I LOVE BYOND!!!!111!
	for(var/atom/A in sources)
		var/p=rand(-2,2) // randomize it for a bit of spice
		if(istype(A,/mob/living))
			var/mob/M=A
			if(M.stat==DEAD)
				p+=ANIMAL_FOODPRIORITY_CORPSES
			if(is_kin(M))
				p+=ANIMAL_FOODPRIORITY_CANNIBAL
			if(M.size > src.size) //we avoid attacking things bigger than us
				p+=ANIMAL_FOODPRIORITY_SIZEDIFF_LARGER
			if(M.size < src.size-2) //smaller things ain't worth our time
				p+=ANIMAL_FOODPRIORITY_SIZEDIFF_SMALLER
			if(istype(A,/mob/living/simple_animal))
				var/mob/living/simple_animal/SA=A
				if(SA.is_poisonous)
					p+=ANIMAL_FOODPRIORITY_UNDESIRABLE
			if(istype(A,/mob/living/simple_animal/complex))
				var/mob/living/simple_animal/complex/CA=A
				if(CA.behavior_flags & ANIMAL_BEHAVIOR_UNDESIRABLE)
					p+=ANIMAL_FOODPRIORITY_UNDESIRABLE
		if(istype(A,/obj/item/weapon/reagent_containers/food/snacks))
			p+=ANIMAL_FOODPRIORITY_PRECOOKED
		if(istype(A,/obj/structure/flora))
			p+=ANIMAL_FOODPRIORITY_PLANTS
		out[A]=p
	
	return out


/mob/living/simple_animal/complex/UnarmedAttack(var/atom/A, var/proximity_flag, var/params)
	if(attack_delayer.next_allowed<=world.time)
		.=..()
		delayNextAttack(2 SECONDS) //fixes hitting same object multiple times rapidly
			

/mob/living/simple_animal/complex/proc/aggro_drawn(var/victim,var/skipsmg=FALSE)
	if(!victim)
		return
	if(!skipsmg && revenge_target != victim)
		get_aggro_msg(victim)
	ai_controller?.wake()
	if(revenge_target != victim)
		revenge_time = 0
	revenge_target = victim
	if( !(behavior_flags & ANIMAL_BEHAVIOR_PACK_DYNAMICS))
		return
	if(istype(revenge_target,/mob/living))
		var/mob/living/T = revenge_target
		if(T.stat != DEAD)
			for(var/mob/living/simple_animal/complex/M in get_objects_in_view())
				if(is_kin(M) && !M.is_kin(revenge_target)) //rally the pack to us, if the target is not kin
					if(M.revenge_target != revenge_target) //if the pack member is not already on this target
						M.aggro_drawn(victim, TRUE) //do this recursively for each. don't kick the bee hive.


/mob/living/simple_animal/complex/proc/attack(var/victim)
	if(!verify_target(victim,1,TRUE))
		return FALSE
	if(is_pacified())
		return FALSE
	if(istype(victim,/mob))
		.= unarmed_attack_mob(victim)
	else
		.= UnarmedAttack(victim,Adjacent(victim))
	if(.)
		get_attack_msg(victim)

/mob/living/simple_animal/complex/proc/tryeat(var/victim)
	if(!verify_target(victim,1,TRUE))
		return FALSE
	target = victim
	if(istype(victim,/mob/living))
		var/mob/living/M=victim
		if(M.stat!=DEAD)
			return attack(victim)
		else
			if(unarmed_attack_mob(victim))
				nutrition+=M.size*5
				emote("me",MESSAGE_SEE,"chomps on \the [victim], tearing them apart!")
				if(M.butchering_drops && M.butchering_drops.len)
					for(var/datum/butchering_product/product in M.butchering_drops)
						while(product.spawn_result(M.loc,M))
							; //you need this semicolon here or else it won't compile because muh whitespace sensitive language
				if(M.meat_type)
					while(M.drop_meat())
						;  //see above.
				M.gib()
				return TRUE
	else if(istype(victim,/obj/item/organ))
		var/obj/item/organ/O=victim
		emote("me",MESSAGE_SEE,"scarfs down \the [O].")
		nutrition+=O.w_class*4
		qdel(O)
		food_target=null
	else if(istype(victim,/obj/structure/flora))
		if(istype(victim,/obj/structure/flora/jungle_berries))
			var/obj/structure/flora/jungle_berries/bush=victim
			if(bush.hasberries)
				visible_message("<b>\The [src]</b> shakes \the [victim].")
				bush.attack_hand(src)
				food_target=null //loose target so it doesn't destroy the bush by then eating it.
				return TRUE
		if(prob(20))
			visible_message("<b>\The [src]</b> nibbles at what's left of \the [victim] into nothing...")
			qdel(victim)
		else
			visible_message("<b>\The [src]</b> nibbles at \the [victim].")
		nutrition+=5
	else if(istype(victim,/obj/item/weapon/reagent_containers/food/snacks))
		var/obj/item/weapon/reagent_containers/food/snacks/F=victim
		visible_message("<b>\The [src]</b> takes a bite out of <b>\the [F]</b>.")
		F.consume(src)
	return TRUE

//stolen from simple_animal/hostile
/mob/living/simple_animal/complex/proc/escape()
	if(!(behavior_flags & ANIMAL_BEHAVIOR_AVOID_CAPTURE))
		return
	if(locked_to)
		UnarmedAttack(locked_to, Adjacent(locked_to))
	if(!isturf(src.loc) && src.loc != null)
		var/atom/A = src.loc
		UnarmedAttack(A, Adjacent(A))

//stolen from simple_animal/hostile
/mob/living/simple_animal/complex/proc/fuckshitup(var/atom/aim)
	if(!aim)
		aim = target
	if(!aim)
		return
	if(!(behavior_flags & ANIMAL_BEHAVIOR_DESTRUCTIVE))
		return
	var/list/smash_dirs = list(0)
	var/targdir = get_dir(src, aim)
	smash_dirs |= widen_dir(targdir) //otherwise smash towards the target
	for(var/dir in smash_dirs)
		var/turf/T = get_step(src, dir)
		for(var/atom/A in T)
			var/static/list/destructible_objects = list(/obj/structure/window,
				 /obj/structure/closet,
				 /obj/structure/table,
				 /obj/structure/grille,
				 /obj/structure/girder,
				 /obj/structure/rack,
				 /obj/structure/railing,
				 /obj/machinery/door/window,
				 /obj/item/tape,
				 /obj/item/toy/balloon/inflated/decoy,
				 /obj/machinery/door/airlock,
				 /obj/machinery/door/firedoor,
				 /obj/item/weapon/beartrap,)
			if(is_type_in_list(A, destructible_objects) && Adjacent(A))
				if(istype(A, /obj/machinery/door/airlock))
					var/obj/machinery/door/airlock/AIR = A
					if(!AIR.density || AIR.locked || AIR.welded || AIR.operating)
						continue
				if(istype(A, /obj/machinery/door/firedoor))
					var/obj/machinery/door/firedoor/FIR = A
					if(!FIR.density || FIR.blocked || FIR.operating)
						continue
				UnarmedAttack(A, Adjacent(A))


//only fired when the mob is within our territory, and we have the TERRITORIAL flag
/mob/living/simple_animal/complex/proc/determine_tresspass(var/mob/trespasser)
	if(!verify_target(trespasser))
		return FALSE
	if(is_pacified())
		return FALSE
	if(istype(trespasser,/mob/living/simple_animal/complex))
		var/mob/living/simple_animal/complex/A=trespasser
		if(A.behavior_flags & ANIMAL_BEHAVIOR_UNDESIRABLE)
			return FALSE
	return !is_kin(trespasser)

//only fired when the mob is seen by us, and we have the AVOID_PRED flag
/mob/living/simple_animal/complex/proc/determine_isthreat(var/mob/individual)
	if(!individual || individual.stat==DEAD)
		return FALSE
	if(is_kin(individual))
		return FALSE
	if(behavior_flags & ANIMAL_BEHAVIOR_AVOID_PRED)
		if(istype(individual,/mob/living/carbon))
			return !(behavior_flags & ANIMAL_BEHAVIOR_TERRITORIAL)
		if(istype(individual,/mob/living/silicon))
			return !(behavior_flags & ANIMAL_BEHAVIOR_TERRITORIAL)
		if(istype(individual,/mob/living/simple_animal))
			return istype(individual,/mob/living/simple_animal/hostile)
		if(istype(individual,/mob/living/simple_animal/complex))
			var/mob/living/simple_animal/complex/A = individual
			return A.behavior_flags & (ANIMAL_BEHAVIOR_PREDATORY | ANIMAL_BEHAVIOR_TERRITORIAL)
	return FALSE


/mob/living/simple_animal/complex/proc/get_aggro_msg(var/individual)
	emote("me",MESSAGE_SEE,"stares alertly at \the [individual].")

/mob/living/simple_animal/complex/proc/get_flee_msg(var/individual)
	emote("me",MESSAGE_SEE,"stares at \the [individual] and runs away.")

/mob/living/simple_animal/complex/proc/get_tesspass_msg(var/individual)
	emote("me",MESSAGE_SEE,"stares alertly at \the [individual].")

/mob/living/simple_animal/complex/proc/get_hunting_msg(var/individual)
	if(istype(individual,/mob))
		emote("me",MESSAGE_SEE,"stares hungrily at \the [individual].")
	else
		visible_message("<b>\The [src]</b> stares hungrily at <b>\the [individual]</b>.")

/mob/living/simple_animal/complex/proc/get_attack_msg(var/individual)
	emote("me",MESSAGE_SEE,"attacks \the [individual]!")

/mob/living/simple_animal/complex/proc/get_idle_sounds(seconds_per_tick)
	if(SPT_PROB_PER(10, 2, seconds_per_tick))
		emote("me",MESSAGE_HEAR, "vocalizes.")


// if you don't want offspring, then return FALSE here.
/mob/living/simple_animal/complex/proc/can_offspring(var/mob/living/simple_animal/complex/mate)
	if(!mate)
		return FALSE
	if(mate.type!=src.type)
		return FALSE
	if(lastmate>0)
		return FALSE
	if((src.gender=="male" && mate.gender=="female") || (mate.gender=="male" && src.gender=="female"))
		return TRUE
	return FALSE

//this proc is ran on the mother only.
/mob/living/simple_animal/complex/proc/generate_offspring(var/mob/living/simple_animal/complex/father)
	var/mob/living/simple_animal/complex/child=new src.type(loc)
	if(!child)
		return FALSE
	child.faction=faction
	child.nutrition=child.max_food*0.5
	return child
	

/mob/living/simple_animal/complex/attack_hand(var/mob/living/carbon/human/H)
	H.delayNextAttack(2 SECONDS)
	if(H.a_intent==I_HURT)
		H.unarmed_attack_mob(src)
		if(health<=0)
			death()
		else
			if(behavior_flags & ANIMAL_BEHAVIOR_RETALIATE)
				aggro_drawn(H)
			else
				flee_target = H
				ai_controller?.wake()
				get_flee_msg(H)
		return
	else if(H.a_intent==I_HELP)
		if(stat!=DEAD)
			trypet(H)
			return
	..()

/mob/living/simple_animal/complex/proc/trypet(var/mob/living/carbon/human/H)
	if(petable)
		H.emote("me",MESSAGE_SEE,"pets \the [src].")
		var/image/heart = image('icons/mob/animal.dmi',src,"heart-ani2")
		heart.plane = ABOVE_HUMAN_PLANE
		flick_overlay(heart, list(H.client), 20)

/mob/living/simple_animal/complex/assaulted_by(var/mob/M,var/weak_assault=FALSE)
	if(stat!=DEAD)
		if(!weak_assault)
			if(behavior_flags & ANIMAL_BEHAVIOR_RETALIATE)
				aggro_drawn(M)
			else
				flee_target = M
				ai_controller?.wake()
				get_flee_msg(M)
	return ..()

/mob/living/simple_animal/complex/unarmed_attacked(mob/living/attacker, damage, damage_type, zone)
	if(stat!=DEAD)
		if(behavior_flags & ANIMAL_BEHAVIOR_RETALIATE)
			aggro_drawn(attacker)
		else
			flee_target = attacker
			ai_controller?.wake()
			get_flee_msg(attacker)
	return ..()

/mob/living/simple_animal/complex/getarmor(var/def_zone, var/type)
	return armor[type] || 0

/mob/living/simple_animal/complex/death()
	..()
	death_logic()

/mob/living/simple_animal/complex/beartrap_act(var/obj/item/weapon/beartrap/trap)
	if(flying)
		return FALSE
	if(size<=SIZE_TINY)
		return FALSE
	trap.trapped = 1
	trap.trappedbear = src
	trap.armed = 0
	playsound(trap, 'sound/effects/snap.ogg', 60, 1)
	trap.lock_atom(src, /datum/locking_category/beartrap)
	adjustBruteLoss(20)
	update_canmove()
	update_icon()
	emote("me", EMOTE_AUDIBLE, "cries out in pain")
	if(behavior_flags & ANIMAL_BEHAVIOR_AVOID_CAPTURE )
		revenge_target = src
	ai_controller?.wake()
	return TRUE

/*
 * Behavior tree leaves. The complex animal is a state machine; the tree maps
 * the escape/interrupt order and each state to a leaf. The leaves run on every
 * controller pass and are written against elapsed time: timers hold deciseconds,
 * chances roll per 2 s with SPT_PROB_PER(), and the attack, the bite and the
 * idle wander goal happen once every 2 s on the pass ai_action_due() reports,
 * after that interval's random wander step. Decisions run on every pass.
 */

/datum/bt_node/ai_behavior/complex_action
/datum/bt_node/ai_behavior/complex_action/proc/get_complex(datum/ai_controller/controller)
	var/mob/living/simple_animal/complex/animal = controller.pawn
	if(!istype(animal, /mob/living/simple_animal/complex) || QDELETED(animal))
		return null
	return animal

/datum/bt_node/ai_behavior/complex_action/tick(datum/ai_controller/controller, seconds_per_tick)
	// Bank the pass (and take the due wander step first) whichever leaf runs
	// first: a pass that resumes an engaged branch skips the leaves before it.
	var/mob/living/simple_animal/complex/animal = get_complex(controller)
	animal?.ai_action_due(seconds_per_tick)
	return ..()

/datum/bt_node/ai_behavior/complex_action/complex_escape
/datum/bt_node/ai_behavior/complex_action/complex_escape/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/complex/animal = get_complex(controller)
	if(animal)
		animal.escape()
	return AI_BEHAVIOR_SUCCEEDED

/datum/bt_node/ai_behavior/complex_action/complex_revenge
	/// TRUE until the first perform of an engagement: like the old
	/// ticks_this_state, the pass that starts the fight does not count.
	var/first_perform = FALSE

/datum/bt_node/ai_behavior/complex_action/complex_revenge/setup(datum/ai_controller/controller)
	var/mob/living/simple_animal/complex/animal = get_complex(controller)
	first_perform = TRUE
	return animal && animal.revenge_target

/datum/bt_node/ai_behavior/complex_action/complex_revenge/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/complex/animal = get_complex(controller)
	if(!animal)
		return AI_BEHAVIOR_FAILED
	var/atom/targ = animal.revenge_target
	if(!targ || QDELETED(targ) || !animal.verify_target(targ, 15))
		animal.revenge_target = null
		animal.ai_stop_moving()
		return AI_BEHAVIOR_FAILED
	// The legacy attacking state re-drew aggro (pack rally, panther hiss) every 2 s.
	if(animal.ai_action_due(seconds_per_tick))
		animal.aggro_drawn(targ, TRUE)
	if(!first_perform)
		animal.revenge_time += seconds_per_tick SECONDS
	first_perform = FALSE
	if(animal.complex_revenge_tick(seconds_per_tick))
		animal.revenge_target = null
		animal.ai_stop_moving()
		return AI_BEHAVIOR_FAILED
	animal.fuckshitup(targ)
	if(get_dist(animal, targ) > 1)
		animal.ai_move_to(targ, 15)
	else
		animal.paced_attack(targ, seconds_per_tick)
	return AI_BEHAVIOR_DELAY

/datum/bt_node/ai_behavior/complex_action/complex_hunt
	/// Deciseconds this hunt has lasted. The old hunting state picked its food
	/// again (25% per 2 s tick) once it had hunted for more than ten ticks, so an
	/// animal does not starve in front of food it cannot reach.
	var/hunt_time = 0

/datum/bt_node/ai_behavior/complex_action/complex_hunt/finish_action(datum/ai_controller/controller, succeeded)
	hunt_time = 0
	return ..()

/datum/bt_node/ai_behavior/complex_action/complex_hunt/setup(datum/ai_controller/controller)
	var/mob/living/simple_animal/complex/animal = get_complex(controller)
	if(!animal)
		return FALSE
	return animal.food_target || animal.nutrition < animal.max_food * 0.5

/datum/bt_node/ai_behavior/complex_action/complex_hunt/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/complex/animal = get_complex(controller)
	if(!animal)
		return AI_BEHAVIOR_FAILED
	if(animal.nutrition > animal.max_food * 0.6)
		animal.food_target = null
		animal.ai_stop_moving()
		return AI_BEHAVIOR_FAILED
	hunt_time += seconds_per_tick SECONDS
	var/atom/targ = animal.food_target
	if(!targ || QDELETED(targ) || !animal.verify_target(targ, 16, TRUE) || (hunt_time > 20 SECONDS && SPT_PROB_PER(25, 2, seconds_per_tick)))
		animal.food_target = animal.pick_food_target()
		targ = animal.food_target
		if(targ)
			animal.get_hunting_msg(targ)
			animal.rally_hunt(targ)
		else //if we can't find a suitable target, move around randomly
			// A new random destination every 2 s, as before.
			if(animal.ai_action_due(seconds_per_tick))
				animal.ai_roam_to(locate(animal.x+rand(-15,15),animal.y+rand(-15,15),animal.z))
			return AI_BEHAVIOR_DELAY
	if(get_dist(animal, targ) > 1)
		animal.fuckshitup(targ)
		animal.ai_move_to(targ, 16)
	else if(animal.ai_action_due(seconds_per_tick))
		// One bite every 2 s: eating has no cooldown of its own.
		animal.tryeat(targ)
	else
		animal.square_up(targ)
	return AI_BEHAVIOR_DELAY

/datum/bt_node/ai_behavior/complex_action/complex_territory
/datum/bt_node/ai_behavior/complex_action/complex_territory/setup(datum/ai_controller/controller)
	var/mob/living/simple_animal/complex/animal = get_complex(controller)
	if(!animal || !animal.territory || !(animal.behavior_flags & ANIMAL_BEHAVIOR_TERRITORIAL))
		return FALSE
	return TRUE

/datum/bt_node/ai_behavior/complex_action/complex_territory/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/complex/animal = get_complex(controller)
	if(!animal)
		return AI_BEHAVIOR_FAILED
	var/atom/targ = animal.trespass_target
	if(targ && (QDELETED(targ) || !animal.verify_target(targ) || get_dist(animal.territory, targ) > 10 || !animal.determine_tresspass(targ)))
		animal.trespass_target = null
		targ = null
	if(!targ)
		for(var/mob/living/M in animal.get_objects_in_view())
			if(get_dist(M, animal.territory) < 5 && animal.determine_tresspass(M))
				animal.trespass_target = M
				animal.get_tesspass_msg(M)
				targ = M
				break
	if(!targ)
		animal.ai_stop_moving()
		return AI_BEHAVIOR_FAILED
	if(get_dist(animal, targ) > 1)
		animal.fuckshitup(targ)
		animal.ai_move_to(targ, 10)
	else
		animal.paced_attack(targ, seconds_per_tick)
	return AI_BEHAVIOR_DELAY

/datum/bt_node/ai_behavior/complex_action/complex_flee
/datum/bt_node/ai_behavior/complex_action/complex_flee/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/complex/animal = get_complex(controller)
	if(!animal)
		return AI_BEHAVIOR_FAILED
	var/atom/threat = animal.flee_target
	if(!threat)
		for(var/mob/living/M in animal.get_objects_in_view())
			if(animal.determine_isthreat(M))
				animal.flee_target = M
				animal.get_flee_msg(M)
				threat = M
				break
	if(!threat)
		return AI_BEHAVIOR_FAILED
	if(QDELETED(threat) || !animal.verify_target(threat, 10) || animal.complex_flee_tick(seconds_per_tick))
		animal.flee_target = null
		animal.ai_stop_moving()
		return AI_BEHAVIOR_FAILED
	animal.fuckshitup(threat)
	var/away_dir = get_dir(threat, animal)
	if(away_dir)
		animal.ai_move_to(get_ranged_target_turf(animal, away_dir, 10), 20)
	return AI_BEHAVIOR_DELAY

/datum/bt_node/ai_behavior/complex_action/complex_special
/datum/bt_node/ai_behavior/complex_action/complex_special/setup(datum/ai_controller/controller)
	var/mob/living/simple_animal/complex/animal = get_complex(controller)
	return animal && animal.special_mode

/datum/bt_node/ai_behavior/complex_action/complex_special/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/complex/animal = get_complex(controller)
	if(!animal || !animal.special_mode)
		return AI_BEHAVIOR_FAILED
	animal.complex_special_action(seconds_per_tick)
	if(animal.special_mode)
		return AI_BEHAVIOR_DELAY
	return AI_BEHAVIOR_SUCCEEDED

/datum/bt_node/ai_behavior/complex_action/complex_idle
/datum/bt_node/ai_behavior/complex_action/complex_idle/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/complex/animal = get_complex(controller)
	if(!animal)
		return AI_BEHAVIOR_FAILED
	animal.complex_idle_action(seconds_per_tick)
	return AI_BEHAVIOR_SUCCEEDED

/// Interrupt watch around one branch of bt_complex_tree(). It never gates the
/// branch (the leaf's own setup does); it only polls the old Life() interrupt
/// for that branch and, when it turns on, aborts a RUNNING lower-priority branch
/// (BT_ABORT_LOWER_PRIORITY), because the tree's selector would otherwise keep
/// resuming the running branch.
/datum/bt_node/decorator/complex_interrupt
	observer_abort = BT_ABORT_LOWER_PRIORITY
	/// Which interrupt: "revenge", "hunger", "territory" or "fear".
	var/interrupt = null

/datum/bt_node/decorator/complex_interrupt/check_condition(datum/ai_controller/controller)
	return TRUE

/datum/bt_node/decorator/complex_interrupt/evaluate_for_observer(datum/ai_controller/controller)
	var/mob/living/simple_animal/complex/animal = controller.pawn
	if(!istype(animal, /mob/living/simple_animal/complex) || QDELETED(animal))
		return FALSE
	switch(interrupt)
		if("revenge")
			// aggro_drawn() switched the old animal to ATTACKING in any state.
			return !!animal.revenge_target
		if("hunger")
			// interrupt_hunger(): not while hunting, attacking or defending.
			return animal.nutrition < animal.max_food * 0.5 && !animal.trespass_target
		if("territory")
			// interrupt_territory(): a trespasser near the territory.
			if(!animal.territory || !(animal.behavior_flags & ANIMAL_BEHAVIOR_TERRITORIAL))
				return FALSE
			if(animal.trespass_target)
				return TRUE
			for(var/mob/living/M in animal.get_objects_in_view())
				if(get_dist(M, animal.territory) < 5 && animal.determine_tresspass(M))
					return TRUE
			return FALSE
		if("fear")
			// interrupt_fear(): a threat in view (or a damage handler's flee_target).
			if(animal.flee_target)
				return TRUE
			for(var/mob/living/M in animal.get_objects_in_view())
				if(animal.determine_isthreat(M))
					return TRUE
			return FALSE
	return FALSE

/// Wraps a complex branch leaf in its interrupt watch. The old Life() checked
/// hunger, territory and fear once per 2 s tick; aggro_drawn() acted at once.
/proc/bt_complex_interrupt(leaf_type, interrupt, polling_rate = 0)
	return list(
		BT_DESC_TYPE = /datum/bt_node/decorator/complex_interrupt,
		interrupt = interrupt,
		polling_rate = polling_rate,
		BT_DESC_CHILDREN = list(list(BT_DESC_TYPE = leaf_type)),
	)

/// Escape, then retaliation/hunger/territory/flee/special flavour, then idle.
/// Each branch owns its own target and returns RUNNING while engaged. A running
/// branch is left when a higher one's old Life() interrupt turns on: revenge
/// (aggro_drawn()) at once over every other branch, hunger (interrupt_hunger())
/// over flee and special but not territory, territory (interrupt_territory())
/// over flee and special, fear (interrupt_fear()) over special. Hunger and
/// territory do not interrupt each other, as HUNTING and DEFENDING were exempt
/// from the old interrupts.
/proc/bt_complex_tree()
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/sequence,
		BT_DESC_CHILDREN = list(
			list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/complex_action/complex_escape),
			list(
				BT_DESC_TYPE = /datum/bt_node/composite/selector,
				BT_DESC_CHILDREN = list(
					bt_complex_interrupt(/datum/bt_node/ai_behavior/complex_action/complex_revenge, "revenge"),
					bt_complex_interrupt(/datum/bt_node/ai_behavior/complex_action/complex_hunt, "hunger", AI_ACTION_INTERVAL),
					bt_complex_interrupt(/datum/bt_node/ai_behavior/complex_action/complex_territory, "territory", AI_ACTION_INTERVAL),
					bt_complex_interrupt(/datum/bt_node/ai_behavior/complex_action/complex_flee, "fear", AI_ACTION_INTERVAL),
					list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/complex_action/complex_special),
					list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/complex_action/complex_idle),
				),
			),
		),
	)

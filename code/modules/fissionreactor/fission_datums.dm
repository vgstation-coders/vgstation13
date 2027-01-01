/*
IN THIS FILE:
datums for the fission reactor, which includes the fuel and reactor
*/
#define FISSIONREACTOR_MELTDOWNTEMP 11000 //temp when shit goes wrong
#define FISSIONREACTOR_DANGERTEMP 9000 //temp to start warning you and to SCRAM
#define FISSIONREACTOR_SAFEENUFFTEMP 2000 //temp where SCRAM resets

/datum/fission_reactor_holder
	var/list/obj/machinery/fissionreactor/fissionreactor_fuelrod/fuel_rods=list() //phase 0 vars, set upon construction
	var/list/obj/machinery/fissionreactor/fissionreactor_controlrod/control_rods=list()
	var/list/obj/machinery/atmospherics/unary/fissionreactor_coolantport/coolant_ports=list()
	var/list/obj/structure/fission_reactor_case/casing_parts=list()
	var/list/breaches=list()
	var/obj/machinery/fissioncontroller/controller=null
	var/heat_capacity=0
	var/fuel_reactivity=1
	var/fuel_reactivity_with_rods=0
	var/fuel_rods_affected_by_rods=0
	var/time_last_ticked=null
	
	var/time_last_sound_emission=0 //used to space out the hum.
	
	var/coolantport_counter=0 // this varible exists to ensure that all coolant ports get treated equally, because if we didn't it would have a flow prefrence towards the ports with lower indexes.
	var/control_rod_insertion=1  //phase 1 vars. modified during runtime
	var/control_rod_target=1 // this is to create a bit of input lag to make things a bit more tense. also allows autoscram to work while the controller is unpowered.
	var/SCRAM=FALSE //all caps because AAAAAAAAAAAAAAAAAAA EVERYBODY PANIC WE'RE ALL GONNA DIE.
	var/coolant_input_amt=1
	var/temperature=T20C //this is set last
	
	var/datum/gas_mixture/coolant

	var/graceperiodtick=3.0 // extra time before a meltdown actually occurs (in seconds). gives you a bit of time to GTFO or save it. this will result in peak kino (i hope)
	
	var/zlevel=0 //positional varibles
	var/origin_x=0
	var/origin_y=0
	var/corner_x=0 //uses corner calculations. this is for the sake of being easier to calculate.
	var/corner_y=0
	var/datum/fission_fuel/fuel=null

	
/datum/fission_reactor_holder/New()
	..()
	coolant = new /datum/gas_mixture
	coolant.temperature = T20C //vaguely room temp.
	coolant.volume = CELL_VOLUME
	fissionreactorlist+=src
	time_last_ticked=world.time
	time_last_sound_emission=world.time

/datum/fission_reactor_holder/Destroy()
	fissionreactorlist-=src //remove from global list
	for(var/obj/machinery/fissionreactor/fissionreactor_fuelrod/fuelrod in fuel_rods) //dissassociate all parts (if any still exist).
		fuelrod.associated_reactor=null
	fuel_rods=list()
	for(var/obj/machinery/fissionreactor/fissionreactor_controlrod/controlrod in control_rods)
		controlrod.associated_reactor=null
	control_rods=list()
	for(var/obj/structure/fission_reactor_case/casing in casing_parts)
		casing.associated_reactor=null
	casing_parts=list()
	for(var/obj/machinery/atmospherics/unary/fissionreactor_coolantport/coolport in coolant_ports)
		coolport.associated_reactor=null
	coolant_ports=list()	
	if(controller)
		controller.associated_reactor=null
		controller=null
	fuel=null
	var/turf/originloc=locate(origin_x,origin_y,zlevel)
	originloc?.return_air().merge(coolant.remove(coolant.total_moles,TRUE,TRUE),TRUE) //dump all coolant to atmos.
	..()

/datum/fission_reactor_holder/proc/copy_data(var/datum/fission_reactor_holder/dst)
	dst.fuel_rods=src.fuel_rods
	dst.control_rods=src.control_rods
	dst.coolant_ports=src.coolant_ports
	dst.casing_parts=src.casing_parts
	dst.controller=src.controller
	
	dst.breaches=src.breaches
	dst.heat_capacity=src.heat_capacity
	dst.fuel_reactivity=src.fuel_reactivity
	dst.fuel_reactivity_with_rods=src.fuel_reactivity_with_rods
	dst.fuel_rods_affected_by_rods=src.fuel_rods_affected_by_rods
	dst.time_last_ticked=src.time_last_ticked
	dst.time_last_sound_emission=src.time_last_sound_emission
	dst.coolantport_counter=src.coolantport_counter
	dst.control_rod_insertion=src.control_rod_insertion
	dst.control_rod_target=src.control_rod_target
	dst.SCRAM=src.SCRAM
	dst.coolant_input_amt=src.coolant_input_amt
	dst.temperature=src.temperature
	dst.coolant=src.coolant
	dst.graceperiodtick=src.graceperiodtick
	dst.fuel=src.fuel
	
	dst.zlevel=src.zlevel
	dst.origin_x=src.origin_x
	dst.origin_y=src.origin_y
	dst.corner_x=src.corner_x
	dst.corner_y=src.corner_y

//to be used after copy_data
/datum/fission_reactor_holder/proc/transfer_part_ownership(var/datum/fission_reactor_holder/dst)
	for(var/obj/machinery/fissionreactor/fissionreactor_fuelrod/fuelrod in fuel_rods)
		fuelrod.associated_reactor=dst
	fuel_rods=list()
	for(var/obj/machinery/fissionreactor/fissionreactor_controlrod/controlrod in control_rods)
		controlrod.associated_reactor=dst
	control_rods=list()
	for(var/obj/structure/fission_reactor_case/casing in casing_parts)
		casing.associated_reactor=dst
	casing_parts=list()
	for(var/obj/machinery/atmospherics/unary/fissionreactor_coolantport/coolport in coolant_ports)
		coolport.associated_reactor=dst
	coolant_ports=list()	
	if(controller)
		controller.associated_reactor=dst
		controller=null
	


/datum/fission_reactor_holder/proc/verify_integrity() //destroys the reactor if too many parts are missing. fixes stuff lingering.
	var/notlookinggood_points=0

	var/exterior_elements=0
	exterior_elements+=coolant_ports.len
	exterior_elements+=casing_parts.len
	exterior_elements+=controller?1:0
	var/expected_exterior=2*abs(origin_x-corner_x)+2*abs(origin_y-corner_y) //also the perimeter. kind of.

	if(exterior_elements<expected_exterior) //missing any at all? (for deconstruction)
		notlookinggood_points++
	if(expected_exterior==0 || exterior_elements/expected_exterior < 0.5) //half the case remaining?
		notlookinggood_points++
	if(!fuel_rods.len) //no fuel rods?
		notlookinggood_points++
	if(!controller) //no controller?
		notlookinggood_points++
	if(!coolant_ports.len) //no coolant ports?
		notlookinggood_points++
	if(!fuel) //no fuel? (to handle deconstruction)
		notlookinggood_points++
	if(coolant.total_moles < 0.5*(coolant.volume/CELL_VOLUME) ) //less than .5 mole per tile of coolant? (draining to deconstruct)
		notlookinggood_points++
	
	if(notlookinggood_points>=3) //if 3 or more criteria are met, something really bad has happened, so just destroy the whole thing.
		qdel(src)
		return FALSE
	return TRUE

/datum/fission_reactor_holder/proc/handledestruction(var/obj/shitgettingfucked)
	if(istype(shitgettingfucked, /obj/machinery/fissioncontroller ))
		controller=null
		breaches+=shitgettingfucked.loc
	if(istype(shitgettingfucked, /obj/machinery/fissionreactor/fissionreactor_fuelrod ))
		fuel_rods-=shitgettingfucked
	if(istype(shitgettingfucked, /obj/machinery/fissionreactor/fissionreactor_controlrod ))
		control_rods-=shitgettingfucked
	if(istype(shitgettingfucked, /obj/structure/fission_reactor_case ))
		casing_parts-=shitgettingfucked
		breaches+=shitgettingfucked.loc
	if(istype(shitgettingfucked, /obj/machinery/atmospherics/unary/fissionreactor_coolantport ))
		coolant_ports-=shitgettingfucked
		breaches+=shitgettingfucked.loc
	
	
	
	recalculatereactorstats() //re-scan the parts to generate the new stats. the show must go on!
	verify_integrity() //unless we are too far gone


/datum/fission_reactor_holder/proc/adopt_part(var/obj/thepart) //for construction on an existing reactor. dangerous.
	if(istype(thepart, /obj/machinery/fissioncontroller ))
		if(controller)
			return FALSE
		controller=thepart
		var/obj/machinery/fissioncontroller/nc=thepart
		nc.associated_reactor=src
	if(istype(thepart, /obj/machinery/fissionreactor/fissionreactor_fuelrod ))
		var/obj/machinery/fissionreactor/fissionreactor_fuelrod/nfr=thepart
		nfr.associated_reactor=src
		fuel_rods+=thepart
	if(istype(thepart, /obj/machinery/fissionreactor/fissionreactor_controlrod ))
		var/obj/machinery/fissionreactor/fissionreactor_controlrod/nfr=thepart
		nfr.associated_reactor=src
		control_rods+=thepart
	if(istype(thepart, /obj/structure/fission_reactor_case ))
		var/obj/structure/fission_reactor_case/nc=thepart
		nc.associated_reactor=src
		casing_parts+=thepart
		for(var/turf/t in breaches)
			if(t==nc.loc)
				breaches-=t
				break
	if(istype(thepart, /obj/machinery/atmospherics/unary/fissionreactor_coolantport ))
		var/obj/machinery/atmospherics/unary/fissionreactor_coolantport/ncp=thepart
		ncp.associated_reactor=src
		coolant_ports+=thepart
		for(var/turf/t in breaches)
			if(t==ncp.loc)
				breaches-=t
				break
	recalculatereactorstats()
	return TRUE

/datum/fission_reactor_holder/proc/considered_on()
	if(!fuel) //no fuel? not on.
		return FALSE
	if(fuel.life<=0.0) //depleted? not on.
		return FALSE
	if(control_rod_insertion>=1.0 && fuel_rods_affected_by_rods==fuel_rods.len ) //if the reaction is halted, it's not on.
		return FALSE
	return TRUE //otherwise, it is.

/datum/fission_reactor_holder/proc/init_resize(var/turf/origin) //code responsible for setting up the parameters of the reactor.
	if(!origin) //something has gone wrong.
		return "unable to locate self"
	
	var/turf/wall_up=get_step(origin,NORTH) //locate(origin.x,origin.y+1,origin.z)
	var/turf/wall_down=get_step(origin,SOUTH)
	var/turf/wall_left=get_step(origin,WEST)
	var/turf/wall_right=get_step(origin,EAST)
	
	var/directions=0
	
	//copy
	var/list/wc = wall_up.contents
	for (var/i=1,i<=wc.len,i++)
		if(istype(wc[i],/obj/structure/fission_reactor_case) || istype(wc[i],/obj/machinery/atmospherics/unary/fissionreactor_coolantport) )
			directions|=NORTH
			break

	wc = wall_down.contents
	for (var/i=1,i<=wc.len,i++)
		if(istype(wc[i],/obj/structure/fission_reactor_case) || istype(wc[i],/obj/machinery/atmospherics/unary/fissionreactor_coolantport) )
			directions|=SOUTH
			break

	wc = wall_left.contents
	for (var/i=1,i<=wc.len,i++)
		if(istype(wc[i],/obj/structure/fission_reactor_case) || istype(wc[i],/obj/machinery/atmospherics/unary/fissionreactor_coolantport) )
			directions|=WEST
			break

	wc = wall_right.contents
	for (var/i=1,i<=wc.len,i++)
		if(istype(wc[i],/obj/structure/fission_reactor_case) || istype(wc[i],/obj/machinery/atmospherics/unary/fissionreactor_coolantport) )
			directions|=EAST
			break
	//paste
	
	//abort if we have an invalid placment (not at a corner)
	if ( ((directions & NORTH) && (directions & SOUTH)) || ((directions & EAST) && (directions & WEST))) //if there are walls on north+south/east+west, it is not in the right spot
		return "reactor controller should be placed in a corner, not a side."
	if ( !(directions & (NORTH | SOUTH) ) || !(directions & (EAST | WEST) ) ) //if there is not a wall at north/south + east/west, it is not in the right spot
		return "reactor controller should be placed in a corner, not on an edge."
		
	var/xs=0
	var/ys=0
	
	//get the lengths of the reactor.
	if(directions&WEST) //x-
		xs=-1
		while(TRUE) //it'll be fiiiiiiiine.	
			var/turf/turftosearch=locate(origin.x+xs-1,origin.y,origin.z)
			var/list/contents = turftosearch.contents
			var/casewasfound=FALSE
			for (var/i=1,i<=contents.len,i++)
				if(istype(contents[i],/obj/structure/fission_reactor_case) || istype(contents[i],/obj/machinery/atmospherics/unary/fissionreactor_coolantport) )
					xs--
					casewasfound=TRUE
					break
			if(!casewasfound) //protip: do not use goto, because the linters are not robust enough for the POWER.
				break
	if(directions&EAST) //x+
		xs=1
		while(TRUE)
			var/turf/turftosearch=locate(origin.x+xs+1,origin.y,origin.z)
			var/list/contents = turftosearch.contents
			var/casewasfound=FALSE
			for (var/i=1,i<=contents.len,i++)
				if(istype(contents[i],/obj/structure/fission_reactor_case) || istype(contents[i],/obj/machinery/atmospherics/unary/fissionreactor_coolantport) )
					xs++
					casewasfound=TRUE
					break
			if(!casewasfound)
				break
	if(directions&NORTH)//y+
		ys=1
		while(TRUE)
			var/turf/turftosearch=locate(origin.x,origin.y+ys+1,origin.z)
			var/list/contents = turftosearch.contents
			var/casewasfound=FALSE
			for (var/i=1,i<=contents.len,i++)
				if(istype(contents[i],/obj/structure/fission_reactor_case) || istype(contents[i],/obj/machinery/atmospherics/unary/fissionreactor_coolantport) )
					ys++
					casewasfound=TRUE
					break
			if(!casewasfound)
				break
	if(directions&SOUTH)//y-
		ys=-1
		while(TRUE)
			var/turf/turftosearch=locate(origin.x,origin.y+ys-1,origin.z)
			var/list/contents = turftosearch.contents
			var/casewasfound=FALSE
			for (var/i=1,i<=contents.len,i++)
				if(istype(contents[i],/obj/structure/fission_reactor_case) || istype(contents[i],/obj/machinery/atmospherics/unary/fissionreactor_coolantport) )
					ys--
					casewasfound=TRUE
					break
			if(!casewasfound)
				break
	
	//now we have to close the corners into a box.
	//we have this:
	// O
	// O
	// O
	// O
	// XOOOOO
	//but need to make it this
	// OOOOOO
	// O    O
	// O    O
	// O    O
	// XOOOOO
	
	if(directions&WEST)
		for (var/searchx=0,searchx>=xs,searchx--) //hey at least this one isn't an infinite loop :)
			var/turf/turftosearch=locate(origin.x+searchx,origin.y+ys,origin.z)
			var/list/contents = turftosearch.contents
			var/casewasfound=FALSE
			for (var/i=1,i<=contents.len,i++)
				if(istype(contents[i],/obj/structure/fission_reactor_case) || istype(contents[i],/obj/machinery/atmospherics/unary/fissionreactor_coolantport) )
					casewasfound=TRUE
					break
			if(!casewasfound)
				return  "failed to find casing at offset [searchx],[ys]" //return because the setup is invalid.
	if(directions&EAST)
		for (var/searchx=0,searchx<=xs,searchx++)
			var/turf/turftosearch=locate(origin.x+searchx,origin.y+ys,origin.z)
			var/list/contents = turftosearch.contents
			var/casewasfound=FALSE
			for (var/i=1,i<=contents.len,i++)
				if(istype(contents[i],/obj/structure/fission_reactor_case) || istype(contents[i],/obj/machinery/atmospherics/unary/fissionreactor_coolantport) )
					casewasfound=TRUE
					break
			if(!casewasfound)
				return "failed to find casing at offset [searchx],[ys]"
	if(directions&SOUTH)
		for (var/searchy=0,searchy>=ys,searchy--)
			var/turf/turftosearch=locate(origin.x+xs,origin.y+searchy,origin.z)
			var/list/contents = turftosearch.contents
			var/casewasfound=FALSE
			for (var/i=1,i<=contents.len,i++)
				if(istype(contents[i],/obj/structure/fission_reactor_case) || istype(contents[i],/obj/machinery/atmospherics/unary/fissionreactor_coolantport) )
					casewasfound=TRUE
					break
			if(!casewasfound)		
				return "failed to find casing at offset [xs],[searchy]"
	if(directions&NORTH)
		for (var/searchy=0,searchy<=ys,searchy++)
			var/turf/turftosearch=locate(origin.x+xs,origin.y+searchy,origin.z)
			var/list/contents = turftosearch.contents
			var/casewasfound=FALSE
			for (var/i=1,i<=contents.len,i++)
				if(istype(contents[i],/obj/structure/fission_reactor_case) || istype(contents[i],/obj/machinery/atmospherics/unary/fissionreactor_coolantport) )
					casewasfound=TRUE
					break
			if(!casewasfound)		
				return "failed to find casing at offset [xs],[searchy]"
	
	//horray, we have verified the case makes a box!
	
	origin_x=origin.x
	origin_y=origin.y
	zlevel=origin.z
	corner_x=origin.x+xs
	corner_y=origin.y+ys

	var/sizex=abs(corner_x-origin_x)+1
	var/sizey=abs(corner_y-origin_y)+1

	coolant.volume=CELL_VOLUME* (sizex-2)*(sizey-2) //sub 2 to make sure there's no casing involved in the internal volume.
	coolant.volume=max(coolant.volume,1) //atmos code will probably shit itself if this is 0.

	heat_capacity=sizex*sizey*1500 // this scales with area as well.
	return null
	
/datum/fission_reactor_holder/proc/determineexplosionsize()
	if(!fuel)
		return list(0,0,0)	
	var/TRP=((fuel.wattage-fuel.absorbance)*fuel.life)
	var/powerfactor=((fuel_reactivity) - ( (fuel_reactivity-fuel_reactivity_with_rods)*control_rod_insertion))
	TRP=ceil(sqrt(0.000001+((powerfactor)+1)*(TRP/25000))) //every 25kw of power nets us 1 tile
	
	return list( floor(TRP*0.55),floor(TRP*0.75),TRP)
	

/datum/fission_reactor_holder/proc/randomtileinreactor()
	return locate( rand( min(origin_x,corner_x),max(origin_x,corner_x) ) , rand(min(origin_y,corner_y),max(origin_y,corner_y)) , zlevel   )
	
/datum/fission_reactor_holder/proc/meltdown()	
	var/dt=(world.time-time_last_ticked)/10
	var/turf/centerturf=locate(origin_x,origin_y,zlevel)
	
	message_admins("Fission reactor meltdown occured in area [centerturf.loc.name] ([formatJumpTo(centerturf,"JMP")])")
	log_game("Fission reactor meltdown occured in area [centerturf.loc.name]")
	var/reactorarea=(max(origin_x,corner_x)-min(origin_x,corner_x)) *  (max(origin_y,corner_y)-min(origin_y,corner_y))
	var/reactorarea2=ceil(reactorarea/5) // 1 fith of the tiles will be eligable to explode
	var/explodeprob = 1
	
	if(fuel)
		explodeprob=max(0,(1-(1/( log(1+max(0,fuel.wattage-fuel.absorbance)/15000)  ))))
		
	for(var/i=1,i<=reactorarea2,i++)
		if(rand()<=0.1*explodeprob*dt)
			var/list/eplodies=determineexplosionsize()
			if(eplodies[3]>0)
				explosion( randomtileinreactor() ,eplodies[1],eplodies[2],eplodies[3])
			
	reactorarea2=ceil(reactorarea/2) //half can melt into radioactive slag
	var/crads=0
	if(fuel)
		crads=((fuel.wattage-fuel.absorbance)*fuel.life)/100000 //100kw nets 1 rad.
	for(var/i=1,i<=reactorarea2,i++)
		if(rand()<=0.5*dt)
			var/turf/t=randomtileinreactor()
			for (var/obj/o in t?.contents)
			
				if(istype(o, /obj/machinery/fissioncontroller))
					new /obj/machinery/corium(o.loc,crads+crads*0.5*(rand()-0.5)) //25% variance on the radiation levels.
					qdel(o)				
				else if(istype(o,/obj/machinery/fissionreactor/fissionreactor_fuelrod))
					new /obj/machinery/corium(o.loc,crads+crads*0.5*(rand()-0.5))
					qdel(o)		
				else if(istype(o,/obj/machinery/fissionreactor/fissionreactor_controlrod))
					new /obj/machinery/corium(o.loc,crads+crads*0.5*(rand()-0.5))
					qdel(o)				
				else if(istype(o,/obj/structure/fission_reactor_case))
					new /obj/machinery/corium(o.loc,crads+crads*0.5*(rand()-0.5))
					qdel(o)				
				else if(istype(o,/obj/machinery/atmospherics/unary/fissionreactor_coolantport))
					new /obj/machinery/corium(o.loc,crads+crads*0.5*(rand()-0.5))
					qdel(o)
				for(var/mob/living/l in range(locate(origin_x,origin_y,zlevel), 10))
					l.apply_radiation(crads*5, RAD_EXTERNAL)
				
	
/datum/fission_reactor_holder/proc/clear_parts() 
	for (var/i=1,i<=casing_parts.len,i++)
		casing_parts[i].associated_reactor=null
	casing_parts=list()
	
	for (var/i=1,i<=coolant_ports.len,i++)
		coolant_ports[i].associated_reactor=null
	coolant_ports=list()
	
	for (var/i=1,i<=control_rods.len,i++)
		control_rods[i].associated_reactor=null
	control_rods=list()
	
	for (var/i=1,i<=fuel_rods.len,i++)
		fuel_rods[i].associated_reactor=null
	fuel_rods=list()
	
	fuel_reactivity=0
	fuel_rods_affected_by_rods=0
	fuel_reactivity_with_rods=0

/datum/fission_reactor_holder/proc/init_parts() //this assigns the reactor to the parts and vice versa
	clear_parts()
	for (var/y=min(origin_y,corner_y), y<=max(origin_y,corner_y),y++ )
		for (var/x=min(origin_x,corner_x), x<=max(origin_x,corner_x),x++ )
			var/turf/turftosearch=locate(x,y,zlevel)//locate(origin_x+x,origin_y+y,zlevel)
			var/list/contents = turftosearch.contents
			for (var/i=1,i<=contents.len,i++)
					
				if(istype(contents[i], /obj/structure/fission_reactor_case )) //look, i don't like all the copy paste either.
					var/obj/structure/fission_reactor_case/this_thing=contents[i]
					this_thing.associated_reactor=src
					casing_parts.Add(this_thing)
					break
				if(istype(contents[i], /obj/machinery/atmospherics/unary/fissionreactor_coolantport )) //but these are different subtypes
					var/obj/machinery/atmospherics/unary/fissionreactor_coolantport/this_thing=contents[i]
					this_thing.associated_reactor=src
					coolant_ports.Add(this_thing)
					break
				if(istype(contents[i], /obj/machinery/fissionreactor/fissionreactor_controlrod )) //so we kind of have to snowflake it to hell
					var/obj/machinery/fissionreactor/fissionreactor_controlrod/this_thing=contents[i]
					this_thing.associated_reactor=src
					control_rods.Add(this_thing)
					break
				if(istype(contents[i], /obj/machinery/fissionreactor/fissionreactor_fuelrod ))
					var/obj/machinery/fissionreactor/fissionreactor_fuelrod/this_thing=contents[i]
					this_thing.associated_reactor=src
					fuel_rods.Add(this_thing)
					break
	
	for (var/i=1,i<=control_rods.len,i++)
		control_rods[i].update_icon()

	for (var/i=1,i<=fuel_rods.len,i++)
		fuel_rods[i].update_icon()
	recalculatereactorstats()

/datum/fission_reactor_holder/proc/recalculatereactorstats()
	fuel_reactivity_with_rods=0
	fuel_reactivity=0
	fuel_rods_affected_by_rods=0
	
	for (var/i=1,i<=fuel_rods.len,i++)
		var/reactivity=fuel_rods[i].get_reactivity()
		var/controlled=fuel_rods[i].get_iscontrolled()
		
		fuel_reactivity+=reactivity
		fuel_reactivity_with_rods+=(controlled ? 0 : reactivity)
		fuel_rods_affected_by_rods+=(controlled ? 1 : 0)
	if(fuel_rods.len)
		fuel_reactivity/=fuel_rods.len //average them out.
		fuel_reactivity_with_rods/=fuel_rods.len
	
/datum/fission_reactor_holder/proc/update_all_icos()
	for (var/i=1,i<=control_rods.len,i++)
		control_rods[i].update_icon()
		
	for (var/i=1,i<=fuel_rods.len,i++)
		fuel_rods[i].update_icon()


/datum/fission_reactor_holder/proc/turf_in_reactor(var/turf/location) //returns 0 if it is not in. 1 if it is exterior, and 2 if it is interior
	if(location.z!=zlevel)
		return 0
	var/xs=min(origin_x,corner_x)
	var/xe=max(origin_x,corner_x)
	var/ys=min(origin_y,corner_y)
	var/ye=max(origin_y,corner_y)
	
	if(location.x>=xs && location.x<=xe && location.y>=ys && location.y<=ye) //within the bounds of the reactor?
		if(location.x==xs || location.x==xe || location.y==ys || location.y==ye) //if we are on an edge
			return 1
		return 2
	return 0
	
	
/datum/fission_reactor_holder/proc/fissioncycle() //what makes the heat.
	var/dt=(world.time-time_last_ticked)/10
	if (SCRAM)
		control_rod_target=1
		if(temperature<=FISSIONREACTOR_SAFEENUFFTEMP)
			SCRAM=FALSE

	
	if(control_rod_target>control_rod_insertion) //5% insertion increment per second
		control_rod_insertion=min((0.05*dt*(SCRAM ? 1.5 : 1.0))+control_rod_insertion,control_rod_target) //rods fall 50% faster when shit is going down to hitting the fan town.
	else if(control_rod_target<control_rod_insertion)
		control_rod_insertion=max(control_rod_insertion-0.05*dt,control_rod_target)


	if(!fuel)
		return
	if(fuel.life<=0)
		return
	if (fuel.lifetime<=0)
		fuel.life=0
		return
	if(fuel.wattage<=0)
		return
		
	var/speedfactor=fuel_rods.len - (fuel_rods_affected_by_rods*control_rod_insertion)
	var/powerfactor=fuel_rods.len*((fuel_reactivity) - ( (fuel_reactivity-fuel_reactivity_with_rods)*control_rod_insertion))

	var/totalpowertodump=0
	speedfactor*=fuel.get_fuel_life_factor()
	if(fuel.wattage < fuel.absorbance) //slow down the reaction if there's not enuff powah
		totalpowertodump=0
	else
		totalpowertodump=(fuel.wattage-fuel.absorbance)*dt
	

	if (fuel.lifetime>0)
		fuel.life-= (speedfactor*dt)/fuel.lifetime
		fuel.life=max(0,fuel.life)
	else
		fuel.life=0
		return
	
	temperature+=totalpowertodump*powerfactor/heat_capacity
	
	
	
/datum/fission_reactor_holder/proc/coolantcycle()
	var/dt=(world.time-time_last_ticked)/10
	
	coolant_input_amt=1.0
	if (controller && controller.coolant_throttle)
		coolant_input_amt = (temperature>FISSIONREACTOR_SAFEENUFFTEMP/2.0) ? 1.0 : 0.0 
	
	if(coolant_ports.len)
		for(var/i=1, i<=coolant_ports.len,i++)
			var/real_index= ((i+coolantport_counter)%coolant_ports.len)+1 //this way we spread out any first index prefrence.
			var/obj/machinery/atmospherics/unary/fissionreactor_coolantport/coolant_port=coolant_ports[real_index]
			coolant_port.transfer_reactor()	
		coolantport_counter++
		coolantport_counter=(coolantport_counter%coolant_ports.len)+1 //shift it around.	
	
	//unrealistically, the heat transfer is 100% between the 2 sources.
	//too bad.
	var/chp=coolant.heat_capacity()
	var/newtemp=(chp*coolant.temperature + heat_capacity*temperature)/(chp+heat_capacity)
	
	var/heatconductivitycoeff=1- (0.5**dt) //dt=2 seconds: 75% heat transference. dt->inf, %->100. dt=0:0%
	
	coolant.temperature=newtemp*heatconductivitycoeff + (1-heatconductivitycoeff)*coolant.temperature
	temperature=newtemp*heatconductivitycoeff + (1-heatconductivitycoeff)*temperature
	
	
/datum/fission_reactor_holder/proc/misccycle() //cleanup and other checks
	var/dt=(world.time-time_last_ticked)/10
	var/powerfactor=fuel_rods.len*((fuel_reactivity) - ( (fuel_reactivity-fuel_reactivity_with_rods)*control_rod_insertion))
	var/fuelpower=0
	if(fuel)
		fuelpower=max( (fuel.wattage+(fuel.wattage-fuel.absorbance))/2 ,0)
	
	for(var/turf/breachlocation in breaches)
		if(rand()>0.5) //50% chance every tick to leak
			var/datum/gas_mixture/removed= coolant.remove(coolant.total_moles*0.5*dt*rand(),TRUE,TRUE) //when we leak, leak 0-50% of the coolant
			breachlocation.return_air().merge(removed,TRUE)
		for(var/mob/living/l in range(breachlocation, 10))
			var/rads = (  fuelpower*powerfactor/100000   ) * sqrt(1/(max(get_dist(l, breachlocation), 1)))
			l.apply_radiation(rads, RAD_EXTERNAL)
	
	if(temperature>=FISSIONREACTOR_MELTDOWNTEMP)
		if(graceperiodtick<=0)
			meltdown()
		else
			if(graceperiodtick==3.0)
				var/turf/centerturf=locate(origin_x,origin_y,zlevel)
				message_admins("A meltdown is probably just about to occur in area [centerturf.loc.name] ([formatJumpTo(centerturf,"JMP")]).")
			graceperiodtick-=dt
	else
		graceperiodtick=3.0

	verify_integrity()
	time_last_ticked=world.time
	

/datum/fission_reactor_holder/proc/emitsound()
	if(!considered_on())
		return
	//the hum is 2 seconds long and steps can be 0.7 seconds apart, so waiting any longer than this leaves silence between two of them.
	if (world.time >= time_last_sound_emission + 1.2 SECONDS)
		time_last_sound_emission=world.time
		for(var/mob/living/M in player_list)
			if(!M.client)
				continue
			if(M.loc?.z!=zlevel) //no loc while a late joiner answers a prompt.
				continue	
			var/dx1=abs(M.loc.x-origin_x)
			var/dx2=abs(M.loc.x-corner_x)
			var/dy1=abs(M.loc.y-origin_y)
			var/dy2=abs(M.loc.y-corner_y)
			var/dist=max(min(dx1,dx2),min(dy1,dy2))
			if( dist<11) //within 10 tiles of a reactor edge
				var/sound/S = sound('sound/machines/fission/reactor_hum.ogg')
				S.pan=0
				if (M.loc.x>origin_x && M.loc.x > corner_x)
					//pan right
					S.pan=min(dx1,dx2)*-5
				else if (M.loc.x<origin_x && M.loc.x < corner_x)
					//pan left
					S.pan=min(dx1,dx2)*5
				
				S.falloff = 2
				S.volume=23*(1-control_rod_insertion)+10
				M << S
			


/datum/fission_fuel
	var/datum/reagents/fuel= null
	var/life=1.0 //1.0 is full life, 0 is depleted. MAKE SURE it is always 0-1 or shit WILL go wrong.
	
	//these are rederived when making a new one, so these can be whatever.
	var/lifetime=0  //time in seconds that the fuel will burn for at base.
	var/wattage=0 // heat which will be added.
	var/absorbance=0 //subtraced from above to get total emission.

/datum/fission_fuel/New(storage_size)
	fuel= new /datum/reagents(storage_size) //this probably isn't the best way to do things, but that's a problem for future me (someone else) to deal with.



	
/datum/fission_fuel/proc/add_shit_to(var/reagent, var/amount,var/datum/reagents/holder)	//this exists because reagent code really wants an atom. but this is a datum. sux to be them. this is simpler, anyways.
	for (var/datum/reagent/R in holder.reagent_list)
		if (R.id == reagent)
			R.volume += amount
			holder.amount_cache[R.id]=R.volume
			holder.update_total()
			rederive_stats()
			return 0
	var/datum/reagent/D = chemical_reagents_list[reagent]
	if(D)
		var/datum/reagent/R = new D.type()

		holder.reagent_list += R
		R.holder = holder
		R.volume = amount
		holder.amount_cache[R.id]=amount
		holder.update_total()
		rederive_stats()
		return 0
	else
		return 1
	
/datum/fission_fuel/proc/take_shit_from(var/reagent, var/amount,var/datum/reagents/holder)
	for (var/datum/reagent/R in holder.reagent_list)
		if(R.id==reagent)
			var/taken=min(amount,R.volume)
			R.volume=max(R.volume-amount,0)
			holder.amount_cache[R.id]=amount
			holder.update_total()
			rederive_stats()
			return taken 
			
	return 0		
	
	
	
	
/datum/fission_fuel/proc/rederive_stats() //should be called whenever you change the materials
	if(!fuel)
		lifetime=0
		wattage=0
		absorbance=0
		return	
	var/thislifetime=0
	var/thiswattage=0	
	var/thisabsorbance=0
	
	for(var/datum/reagent/R in fuel.reagent_list)
		if (R.fission_time)
			thislifetime+=R.fission_time* (fuel.amount_cache[R.id] + 0)/(fuel.total_volume) //fuel time is a weighted average
		thiswattage+=R.fission_power*fuel.amount_cache[R.id]
		thisabsorbance+=R.fission_absorbtion*fuel.amount_cache[R.id]

	lifetime=max(thislifetime,0)
	wattage=max(thiswattage,0)
	absorbance=max(thisabsorbance,0)
	
/datum/fission_fuel/proc/get_products()	//fission products.
	var/datum/reagents/products = new /datum/reagents(fuel.maximum_volume)

	if(!fuel)
		return products
	
	var/list/normal_reagents=new()
	for(var/datum/reagent/R in fuel.reagent_list)
		normal_reagents[R.id]=fuel.amount_cache[R.id]
	var/highest=0
	for(var/Rid in normal_reagents)
		highest=max(highest,normal_reagents[Rid])
	if(highest>0)
		for(var/Rid in normal_reagents)
			normal_reagents[Rid]/=highest
		
	for(var/datum/reagent/R in fuel.reagent_list)
		var/reagamt=fuel.amount_cache[R.id] //reagent amount.
		if (reagamt<=0) //skip reagents we don't have.
			continue
		var/fissionprods=R.irradiate(normal_reagents)
		for(var/RID in fissionprods) //associative lists hurt my brain. don't think too hard about how they work, ok?
			var/RCT=fissionprods[RID]
			add_shit_to(RID, reagamt*RCT*(1.0-life),products) // we multiply the proportion of outputs by the amount of that fuel type, by the amount we actually processed.
		add_shit_to(R.id, life*reagamt ,products) //add unspent fuel back.
			
	
	return products

/datum/fission_fuel/proc/get_fuel_life_factor() //call after rederive_stats()
	if(!wattage)
		return 1.0
	if(absorbance > wattage)
		return wattage/(2*absorbance-wattage)
	return 1.0

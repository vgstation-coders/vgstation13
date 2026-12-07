//Procedures in this file: Robotic limbs attachment
//////////////////////////////////////////////////////////////////
//						LIMB SURGERY							//
//////////////////////////////////////////////////////////////////

/datum/surgery_step/limb
	can_infect = 1

/datum/surgery_step/limb/can_use(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	if (!hasorgans(target))
		return 0
	var/datum/organ/external/affected = target.get_organ(target_zone)
	if (!affected || affected.name == LIMB_HEAD)
		return 0
	if (!(affected.status & ORGAN_DESTROYED))
		return 0
	if (affected.parent)
		if (affected.parent.status & ORGAN_DESTROYED)
			return 0
	return 1


//////CUT///////
/datum/surgery_step/limb/cut/tool_quality(obj/item/tool, mob/living/user)
	. = ..()
	if(!tool.is_sharp())
		return 0

/datum/surgery_step/limb/cut
	allowed_tools = list(
		/obj/item/tool/scalpel = 100,
		/obj/item/weapon/melee/blood_dagger = 90,
		/obj/item/weapon/kitchen/utensil/knife/large = 75,
		/obj/item/weapon/shard = 50,
		/obj/item/soulstone/gem = 0,
		/obj/item/soulstone = 50,
		)

	duration = 8 SECONDS

/datum/surgery_step/limb/cut/begin_step(mob/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("[user] starts cutting away flesh where [target]'s [affected.display_name] used to be with \the [tool].", \
	"You start cutting away flesh where [target]'s [affected.display_name] used to be with \the [tool].")
	..()

/datum/surgery_step/limb/cut/end_step(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("<span class='notice'>[user] cuts away flesh where [target]'s [affected.display_name] used to be with \the [tool].</span>",	\
	"<span class='notice'>You cut away flesh where [target]'s [affected.display_name] used to be with \the [tool].</span>")
	affected.status |= ORGAN_CUT_AWAY

/datum/surgery_step/limb/cut/fail_step(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	if (affected.parent)
		affected = affected.parent
		user.visible_message("<span class='warning'>[user]'s hand slips, cutting [target]'s [affected.display_name] open!</span>", \
		"<span class='warning'>Your hand slips,  cutting [target]'s [affected.display_name] open!</span>")
		affected.createwound(CUT, 10)



////////MEND////////
/datum/surgery_step/limb/mend
	allowed_tools = list(
		/obj/item/tool/retractor = 100,
		/obj/item/tool/crowbar = 75,
		/obj/item/weapon/kitchen/utensil/fork = 50,
		)

	duration = 8 SECONDS

/datum/surgery_step/limb/mend/can_use(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	return ..() && affected.status & ORGAN_CUT_AWAY

/datum/surgery_step/limb/mend/begin_step(mob/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("[user] is beginning to reposition flesh and nerve endings where [target]'s [affected.display_name] used to be with [tool].", \
	"You start repositioning flesh and nerve endings where [target]'s [affected.display_name] used to be with [tool].")
	..()

/datum/surgery_step/limb/mend/end_step(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("<span class='notice'>[user] has finished repositioning flesh and nerve endings where [target]'s [affected.display_name] used to be with [tool].</span>",	\
	"<span class='notice'>You have finished repositioning flesh and nerve endings where [target]'s [affected.display_name] used to be with [tool].</span>")
	affected.open = 3

/datum/surgery_step/limb/mend/fail_step(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	if (affected.parent)
		affected = affected.parent
		user.visible_message("<span class='warning'>[user]'s hand slips, tearing flesh on [target]'s [affected.display_name]!</span>", \
		"<span class='warning'>Your hand slips, tearing flesh on [target]'s [affected.display_name]!</span>")
		target.apply_damage(10, BRUTE, affected)



//////PREPARE///////
/datum/surgery_step/limb/prepare/tool_quality(obj/item/tool, mob/living/user)
	. = ..()
	if(!tool.is_hot())
		return 0

/datum/surgery_step/limb/prepare
	allowed_tools = list(
		/obj/item/tool/cautery = 100,
		/obj/item/tool/scalpel/laser = 100,
		/obj/item/clothing/mask/cigarette = 75,
		/obj/item/weapon/lighter = 50,
		/obj/item/tool/weldingtool = 25,
		)

	duration = 6 SECONDS

/datum/surgery_step/limb/prepare/can_use(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	return ..() && affected.open == 3

/datum/surgery_step/limb/prepare/begin_step(mob/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("[user] starts adjusting area around [target]'s [affected.display_name] with \the [tool].", \
	"You start adjusting area around [target]'s [affected.display_name] with \the [tool].")
	..()

/datum/surgery_step/limb/prepare/end_step(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("<span class='notice'>[user] has finished adjusting the area around [target]'s [affected.display_name] with \the [tool].</span>",	\
	"<span class='notice'>You have finished adjusting the area around [target]'s [affected.display_name] with \the [tool].</span>")
	affected.status |= ORGAN_ATTACHABLE
	affected.amputated = 1
	affected.setAmputatedTree()
	affected.open = 0

/datum/surgery_step/limb/prepare/fail_step(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	if (affected.parent)
		affected = affected.parent
		user.visible_message("<span class='warning'>[user]'s hand slips, searing [target]'s [affected.display_name]!</span>", \
		"<span class='warning'>Your hand slips, searing [target]'s [affected.display_name]!</span>")
		target.apply_damage(10, BURN, affected)



//////ATTACH///////
/datum/surgery_step/limb/attach
	allowed_tools = list(
		/obj/item/robot_parts = 100,
		)
	can_infect = 0
	duration = 8 SECONDS
	blood_level = 0

/datum/surgery_step/limb/attach/can_use(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)

	var/obj/item/robot_parts/p = tool
	var/datum/organ/external/affected = target.get_organ(target_zone)
	if(!(affected.status & ORGAN_ATTACHABLE) || !istype(p))
		return 0 //not even ready for this and we're assuming they're using a fucking robot part!
	if (p.part)
		if (!(target_zone in p.part))
			return 0
	if(isslimeperson(target))
		to_chat(user, "<span class='info'>You're not even sure how to secure this to \the [target].</span>")
		return 0
	return ..()

/datum/surgery_step/limb/attach/begin_step(mob/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("[user] starts attaching [tool] where [target]'s [affected.display_name] used to be.", \
	"You start attaching [tool] where [target]'s [affected.display_name] used to be.")

/datum/surgery_step/limb/attach/end_step(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("<span class='notice'>[user] has attached [tool] where [target]'s [affected.display_name] used to be.</span>",	\
	"<span class='notice'>You have attached [tool] where [target]'s [affected.display_name] used to be.</span>")

	affected.attach(tool)

/datum/surgery_step/limb/attach/fail_step(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("<span class='warning'>[user]'s hand slips, damaging connectors on [target]'s [affected.display_name]!</span>", \
	"<span class='warning'>Your hand slips, damaging connectors on [target]'s [affected.display_name]!</span>")
	target.apply_damage(10, BRUTE, affected)



///////ATTACH PLANK///////
/datum/surgery_step/limb/attach_plank
	allowed_tools = list(
		/obj/item/weapon/peglimb=100,
		)

	can_infect = 0
	duration = 8 SECONDS
	blood_level = 0

/datum/surgery_step/limb/attach_plank/can_use(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	if(isslimeperson(target))
		to_chat(user, "<span class='info'>You're not even sure how to secure this to \the [target].</span>")
		return 0
	return ..() && affected.status & ORGAN_ATTACHABLE

/datum/surgery_step/limb/attach_plank/begin_step(mob/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("[user] starts attaching [tool] where [target]'s [affected.display_name] used to be.", \
	"You start attaching [tool] where [target]'s [affected.display_name] used to be.")

/datum/surgery_step/limb/attach_plank/end_step(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("<span class='notice'>[user] has attached [tool] where [target]'s [affected.display_name] used to be.</span>",	\
	"<span class='notice'>You have attached [tool] where [target]'s [affected.display_name] used to be.</span>")

	affected.attach(tool)

/datum/surgery_step/limb/attach_plank/fail_step(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("<span class='warning'>[user]'s hand slips, damaging connectors on [target]'s [affected.display_name]!</span>", \
	"<span class='warning'>Your hand slips, damaging connectors on [target]'s [affected.display_name]!</span>")
	target.apply_damage(10, BRUTE, affected)



///////ATTACH FLESH///////
/datum/surgery_step/limb/attach_flesh
	allowed_tools = list(
		/obj/item/organ/external = 100,
		)

	can_infect = 0

	duration = 8 SECONDS

/datum/surgery_step/limb/attach_flesh/can_use(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)

	var/obj/item/organ/external/o = tool
	var/datum/organ/external/affected = target.get_organ(target_zone)
	if(!(affected.status & ORGAN_ATTACHABLE) || !istype(o))
		return 0
	if (o.part)
		if (!(target_zone == o.part))
			return 0
	if(isslimeperson(target))
		if(!o.species || !istype(o.species, /datum/species/slime))
			to_chat(user, "<span class='info'>You're not even sure how to secure this to \the [target].</span>")
			return 0
	return ..()

/datum/surgery_step/limb/attach_flesh/begin_step(mob/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("[user] starts attaching [tool] where [target]'s [affected.display_name] used to be.", \
	"You start attaching [tool] where [target]'s [affected.display_name] used to be.")

/datum/surgery_step/limb/attach_flesh/end_step(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("<span class='notice'>[user] has attached [tool] where [target]'s [affected.display_name] used to be.</span>",	\
	"<span class='notice'>You have attached [tool] where [target]'s [affected.display_name] used to be.</span>")

	affected.attach(tool)

/datum/surgery_step/limb/attach_flesh/fail_step(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("<span class='warning'>[user]'s hand slips, damaging connectors on [target]'s [affected.display_name]!</span>", \
	"<span class='warning'>Your hand slips, damaging connectors on [target]'s [affected.display_name]!</span>")
	target.apply_damage(10, BRUTE, affected)



/////ROBOTIZE IN PLACE///////
// Replaces the working parts of an existing organic limb with robotic ones
// without detaching it.  The limb must be opened first, like any deep surgery.
/datum/surgery_step/limb/robotize
	// A robot part is the explicit opt-in: cable coil and welders already
	// belong to routine surgery steps and must not be hijacked.
	allowed_tools = list(
		/obj/item/robot_parts = 100,
		)

	can_infect = 0
	blood_level = 0
	duration = 10 SECONDS

/datum/surgery_step/limb/robotize/proc/is_core_zone(var/target_zone)
	return target_zone == LIMB_CHEST || target_zone == LIMB_GROIN || target_zone == LIMB_HEAD

/datum/surgery_step/limb/robotize/proc/part_matches(var/target_zone, var/obj/item/robot_parts/part)
	if(target_zone == LIMB_HEAD)
		return istype(part, /obj/item/robot_parts/head)
	if(target_zone == LIMB_CHEST || target_zone == LIMB_GROIN)
		return istype(part, /obj/item/robot_parts/chest)
	if(part.part)
		return target_zone in part.part
	return FALSE

/datum/surgery_step/limb/robotize/can_use(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	if(!hasorgans(target))
		return 0
	var/obj/item/robot_parts/part = tool
	if(!istype(part))
		return 0
	var/datum/organ/external/affected = target.get_organ(target_zone)
	if(!affected || !affected.is_existing() || !affected.is_organic())
		return 0
	if(affected.open < 1)
		return 0
	if(!part_matches(target_zone, part))
		return 0
	return 1

/datum/surgery_step/limb/robotize/begin_step(mob/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	if(is_core_zone(target_zone) && !target.can_be_full_body_prosthetic_species())
		to_chat(user, "<span class='warning'>You can't fit a full robotic body to \a [target.species ? target.species.name : "creature"].</span>")
		return
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("[user] starts replacing the flesh and bone in [target]'s [affected.display_name] with robotic parts.", \
	"You start replacing the flesh and bone in [target]'s [affected.display_name] with robotic parts.")
	..()

/datum/surgery_step/limb/robotize/end_step(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	if(is_core_zone(target_zone) && !target.can_be_full_body_prosthetic_species())
		return
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("<span class='notice'>[user] has finished converting [target]'s [affected.display_name] into a robotic limb.</span>", \
	"<span class='notice'>You have finished converting [target]'s [affected.display_name] into a robotic limb.</span>")
	affected.robotize(FALSE)
	affected.wounds = list()
	affected.brute_dam = 0
	affected.burn_dam = 0
	affected.germ_level = 0
	affected.open = 0
	qdel(tool)
	target.refresh_full_body_prosthesis()

/datum/surgery_step/limb/robotize/fail_step(mob/living/user, mob/living/carbon/human/target, target_zone, obj/item/tool)
	var/datum/organ/external/affected = target.get_organ(target_zone)
	user.visible_message("<span class='warning'>[user]'s hand slips, damaging the half-built connectors in [target]'s [affected.display_name]!</span>", \
	"<span class='warning'>Your hand slips, damaging the half-built connectors in [target]'s [affected.display_name]!</span>")
	target.apply_damage(10, BRUTE, affected)

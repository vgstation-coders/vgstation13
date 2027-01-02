/datum/component/hyper_thorns

/datum/component/hyper_thorns/register_with_parent()
	parent.register_event(/event/item_picked_up, src, nameof(src::on_item_picked_up()))
	parent.register_event(/event/cleaned_blood, src, nameof(src::on_cleaned_blood()))

/datum/component/hyper_thorns/unregister_from_parent()
	parent.unregister_event(/event/item_picked_up, src, nameof(src::on_item_picked_up()))
	parent.unregister_event(/event/cleaned_blood, src, nameof(src::on_cleaned_blood()))

/datum/component/hyper_thorns/proc/on_item_picked_up(obj/item/item)
	var/mob/living/carbon/human/H = parent
	if(!istype(H))
		return
	var/datum/organ/external/affecting = H.get_organ(pick(LIMB_RIGHT_HAND, LIMB_LEFT_HAND))
	if(affecting && affecting.is_organic())
		affecting.take_damage(HYPER_THORN_DAMAGE, 0, 0, "plant thorns")
		H.UpdateDamageIcon()
		H.updatehealth()
	else
		H.adjustBruteLoss(HYPER_THORN_DAMAGE)
	if(item)
		to_chat(H, "<span class='danger'>The embedded thorns in your hand dig deeper as you grab \the [item]!</span>")

/datum/component/hyper_thorns/proc/on_cleaned_blood()
	qdel(src)

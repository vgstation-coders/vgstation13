/datum/component/hyper_thorns

/datum/component/hyper_thorns/proc/hurt_hand(mob/living/carbon/human/H, obj/item/picked)
	if(!istype(H))
		return
	var/datum/organ/external/affecting = H.get_organ(pick(LIMB_RIGHT_HAND, LIMB_LEFT_HAND))
	if(affecting && affecting.is_organic())
		affecting.take_damage(HYPER_THORN_DAMAGE, 0, 0, "plant thorns")
		H.UpdateDamageIcon()
		H.updatehealth()
	else
		H.adjustBruteLoss(HYPER_THORN_DAMAGE)
	if(picked)
		to_chat(H, "<span class='danger'>The embedded thorns in your hand dig deeper as you grab \the [picked]!</span>")

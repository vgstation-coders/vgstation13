#define FLASH_ID_ANIM  "flash_id_anim"
#define FLASH_BADGE_ANIM "flash_badge_anim"
#define FLASH_BADGE_CORD_ANIM "flash_badge_cord_anim"


var/flash_pixel_offsets = list(
	"base"=list(
		FLASH_ID_ANIM=list(
			"hand_shape" = "id",
			"left"  = list("x"=  4, "y" =  -3),
			"right" = list("x"= -5, "y" =  0)
		),
		FLASH_BADGE_ANIM=list(
			"hand_shape" = "badge",
			"left"  = list("x"=  7, "y" =  -1),
			"right" = list("x"= -7, "y" =  -2)
		),
		FLASH_BADGE_CORD_ANIM=list(
			"hand_shape" = "badge",
			"left"  = list("x"=  7, "y" =  -1),
			"right" = list("x"= -7, "y" =  -2)
		)
	),
	"vox"=list(
		FLASH_ID_ANIM=list(
			"hand_shape" = "id",
			"left"  = list("x"=  5, "y" =  -3),
			"right" = list("x"= -5, "y" =  -1)
		),
		FLASH_BADGE_ANIM=list(
			"hand_shape" = "badge",
			"left"  = list("x"=  8, "y" =  -2),
			"right" = list("x"= -7, "y" =  -2)
		),
		FLASH_BADGE_CORD_ANIM=list(
			"hand_shape" = "badge",
			"left"  = list("x"=  8, "y" =  -4),
			"right" = list("x"= -7, "y" =  -6)
		)
	)
)

// Returns TRUE if it flashed, FALSE if a plain flash was already showing. animation_type is ignored without show_hands.
/proc/flash_object_animation(var/mob/user, var/obj/item/target, var/animation_type=FLASH_ID_ANIM, var/show_hands=TRUE)
	// Credit to pgmzeta of Goonstation for the base hand flash sprite under CC-BY-NC-SA. Modifications made so that
	// the pixels align better with /vg/'s diagonal card as well as to fit other item shapes and other species.
	var/image/hand_image = null
	var/pixel_x_offset = 0
	var/pixel_y_offset = 0

	if(!show_hands && user.object_flash_copy)
		return FALSE

	if(show_hands)
		var/hand_flash_icon_state

		var/species_tag = "base"
		if(isvox(user))
			species_tag = "vox"
		var/hand_shape = flash_pixel_offsets[species_tag][animation_type]["hand_shape"]

		if(user.active_hand == 1)
			hand_flash_icon_state = "hold_[hand_shape]_[species_tag]_right"
			pixel_x_offset = flash_pixel_offsets[species_tag][animation_type]["right"]["x"]
			pixel_y_offset = flash_pixel_offsets[species_tag][animation_type]["right"]["y"]
		else
			hand_flash_icon_state = "hold_[hand_shape]_[species_tag]_left"
			pixel_x_offset = flash_pixel_offsets[species_tag][animation_type]["left"]["x"]
			pixel_y_offset = flash_pixel_offsets[species_tag][animation_type]["left"]["y"]

		var/hand_color = rgb(255, 202, 149)
		if(ishuman(user))
			var/mob/living/carbon/human/h = user

			var/obj/item/equipped_external_suit = h.wear_suit
			if(istype(equipped_external_suit) && equipped_external_suit.body_parts_covered & HANDS)

				hand_color = AverageColor(getFlatIcon(equipped_external_suit))
			else
				var/obj/item/equipped_gloves = h.gloves
				if(istype(equipped_gloves) && equipped_gloves.body_parts_covered & HANDS)
					hand_color = AverageColor(getFlatIcon(equipped_gloves))
				else
					hand_color = h.get_skin_color()

		hand_image = image("icon"='icons/effects/effects.dmi', "icon_state"=hand_flash_icon_state, "layer"=MOB_LAYER+1)
		hand_image.color = hand_color
		hand_image.pixel_x += pixel_x_offset
		hand_image.pixel_y += pixel_y_offset
	user.dir = SOUTH

	var/cached_vis_flags = target.vis_flags
	var/mutable_appearance/item_copy = null
	if(show_hands)
		target.vis_flags |= (VIS_INHERIT_ID | VIS_INHERIT_PLANE | VIS_INHERIT_LAYER)
		target.pixel_x += pixel_x_offset
		target.pixel_y += pixel_y_offset

		user.vis_contents += target
		user.overlays += hand_image
	else
		// A held item is a HUD object (it has a screen_loc), which isn't drawn from vis_contents, so draw a copy as an overlay.
		item_copy = new /mutable_appearance(target.appearance)
		item_copy.plane = FLOAT_PLANE
		item_copy.layer = MOB_LAYER + 1
		user.overlays += item_copy
		user.object_flash_copy = item_copy

	// Scheduled before the delay and the sound, so an error in them can't leave the copy stuck on the user.
	spawn(5)
		end_flash_object_animation(user, target, hand_image, cached_vis_flags, pixel_x_offset, pixel_y_offset, item_copy)

	user.delayNextMove(0.5 SECONDS)
	var/flash_sound = flash_object_sound(show_hands)
	if(flash_sound)
		playsound(user, flash_sound, 40, 1)
	return TRUE

// A proc so a unit test can check it, since a test has no client to hear a sound.
/proc/flash_object_sound(var/show_hands)
	if(show_hands)
		return 'sound/weapons/whip_crack.ogg'
	return null

// A separate proc so a unit test can run the cleanup without waiting.
/proc/end_flash_object_animation(var/mob/user, var/obj/item/target, var/image/hand_image, var/cached_vis_flags, var/pixel_x_offset, var/pixel_y_offset, var/mutable_appearance/item_copy)
	if(item_copy)
		if(user != null)
			user.overlays -= item_copy
			if(user.object_flash_copy == item_copy)
				user.object_flash_copy = null
		return

	if(user != null && hand_image)
		user.overlays -= hand_image

	if(target != null)
		if(user != null)
			user.vis_contents -= target
		target.vis_flags = cached_vis_flags
		target.pixel_x -= pixel_x_offset
		target.pixel_y -= pixel_y_offset

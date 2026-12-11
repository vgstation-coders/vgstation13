//Gashapon vending machine things, probably going to be so broken that I either start over or give up entirely


/obj/machinery/gashapon
	name = "\improper Gashapon Machine"
	desc = "Insert coin, receive capsule!"
	icon = 'icons/obj/gashapon.dmi'
	icon_state = "gashapon"
	anchored = 1
	density = 1
	machine_flags = WRENCHMOVE | FIXED2WORK

/obj/machinery/gashapon/attackby(var/obj/O as obj, var/mob/user as mob)
	if (is_type_in_list(O, list(/obj/item/weapon/coin/, /obj/item/weapon/reagent_containers/food/snacks/chococoin)))
		if(user.drop_item(O, src))
			user.visible_message("<span class='notice'>[user] puts \a [O] into [src] and turns the knob.</span>", "<span class='notice'>You put \a [O] into [src] and turn the knob.</span>")
			src.visible_message("<span class='notice'>[src] clicks softly.</span>")
			playsound(src, 'sound/machines/capsulebuy.ogg', 50, 1)
			sleep(rand(10,15))
			src.visible_message("<span class='notice'>[src] dispenses a capsule!</span>")
			new /obj/item/weapon/capsule(src.loc)
			if(istype(O, /obj/item/weapon/coin/))
				var/obj/item/weapon/coin/real_coin = O
				if(real_coin.string_attached)
					if(prob(30))
						to_chat(user, "<SPAN CLASS='notice'>You were able to force the knob around and successfully pulled \the [O] out before [src] could swallow it.</SPAN>")
						user.put_in_hands(O)
					else if(prob(real_coin.luckiness/10))
						to_chat(user, "<SPAN CLASS='notice'>You just barely were able to pull \the [O] out before [src] could swallow it, lucky!</SPAN>")
						user.put_in_hands(O)
					else
						to_chat(user, "<SPAN CLASS='notice'>You weren't able to pull \the [O] out fast enough, the machine ate it, string and all.</SPAN>")
						qdel(O)
			else
				qdel(O)
	else if(istype(O, /obj/item/weapon/reagent_containers/food/snacks/customizable/candy/coin))
		to_chat(user, "<span class='rose'>That coin is smudgy and oddly soft, you don't think that would work.</span>")
		return
	else
		return ..()


/obj/item/weapon/capsule
	name = "capsule"
	desc = "A capsule from a gashapon machine. What are you waiting for? Open it!"
	icon = 'icons/obj/gashapon.dmi'
	icon_state = "capsule"
	item_state = "capsule"

/obj/item/weapon/capsule/initialize(mapload)
	. = ..()
	icon_state = "capsule[rand(1,12)]"
	pixel_x = rand(-10,10) * PIXEL_MULTIPLIER
	pixel_y = rand(-10,10) * PIXEL_MULTIPLIER

/obj/item/weapon/capsule/ex_act()
	qdel(src)
	return

/obj/item/weapon/capsule/attack_self(mob/M as mob)
	var/capsule_prize = pick(
		/obj/item/toy/gasha/greyshirt,
		/obj/item/toy/gasha/greytide,
		/obj/item/toy/gasha/borertoy,
		/obj/item/toy/gasha/minislime,
		/obj/item/toy/gasha/AI,
		/obj/item/toy/gasha/AI/malf,
		/obj/item/toy/gasha/minibutt,
		/obj/item/toy/gasha/newcop,
		/obj/item/toy/gasha/jani,
		/obj/item/toy/gasha/miner,
		/obj/item/toy/gasha/clown,
		/obj/item/toy/gasha/goliath,
		/obj/item/toy/gasha/basilisk,
		/obj/item/toy/gasha/mommi,
		/obj/item/toy/gasha/guard,
		/obj/item/toy/gasha/hunter,
		/obj/item/toy/gasha/nurse,
		/obj/item/toy/gasha/alium,
		/obj/item/toy/gasha/pomf,
		/obj/item/toy/gasha/engi,
		/obj/item/toy/gasha/atmos,
		/obj/item/toy/gasha/sec,
		/obj/item/toy/gasha/plasman,
		/obj/item/toy/gasha/shard,
		/obj/item/toy/gasha/mime,
		/obj/item/toy/gasha/captain,
		/obj/item/toy/gasha/comdom,
		/obj/item/toy/gasha/doctor,
		/obj/item/toy/gasha/defsquid,
		/obj/item/toy/gasha/wizard,
		/obj/item/toy/gasha/shade,
		/obj/item/toy/gasha/wraith,
		/obj/item/toy/gasha/juggernaut,
		/obj/item/toy/gasha/artificer,
		/obj/item/toy/gasha/harvester,
		/obj/item/toy/gasha/skub,
		/obj/item/toy/gasha/fingerbox,
		/obj/item/toy/gasha/monkeytoy,
		/obj/item/toy/gasha/huggertoy,
		/obj/item/toy/gasha/narnar,
		/obj/item/toy/gasha/quote,
		/obj/item/toy/gasha/quote/curly,
		/obj/item/toy/gasha/quote/malco,
		/obj/item/toy/gasha/quote/scout,
		/obj/item/toy/gasha/mimiga/sue,
		/obj/item/toy/gasha/mimiga/toroko,
		/obj/item/toy/gasha/mimiga/king,
		/obj/item/toy/gasha/mimiga/chaco,
		/obj/item/toy/gasha/mario,
		/obj/item/toy/gasha/mario/luigi,
		/obj/item/toy/gasha/mario/star,
		/obj/item/toy/gasha/bomberman/white,
		/obj/item/toy/gasha/bomberman/black,
		/obj/item/toy/gasha/bomberman/red,
		/obj/item/toy/gasha/bomberman/blue)

	var/obj/item/I = new capsule_prize(M)
	M.u_equip(src, 0)
	M.put_in_hands(I)
	I.add_fingerprint(M)
	to_chat(M, "<span class='notice'>You got \a [I]!</span>")
	qdel(src)
	return

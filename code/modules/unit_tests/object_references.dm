// A link that names an object only works on the ones its menu lists.

/datum/automation/object_reference_test
	var/resets = 0

/datum/automation/object_reference_test/OnReset()
	resets++

/obj/item/weapon/photo/object_reference_test
	var/times_shown = 0

/obj/item/weapon/photo/object_reference_test/show(mob/user)
	times_shown++

/datum/unit_test/object_references
	abstract_type = /datum/unit_test/object_references
	var/mob/living/carbon/human/user

/datum/unit_test/object_references/proc/press(datum/target, list/href_list, mob/presser)
	if(!user)
		user = allocate(/mob/living/carbon/human)
	usr = presser || user
	target.Topic("", href_list)
	usr = null

/datum/unit_test/object_references/chem_master/start()
	var/obj/machinery/chem_master/master = allocate(/obj/machinery/chem_master)
	master.electrolytic = TRUE
	master.container = allocate(/obj/item/weapon/reagent_containers/glass/beaker, master)
	master.container.reagents.add_reagent(INAPROVALINE, 3)
	var/obj/item/weapon/reagent_containers/glass/beaker/other = allocate(/obj/item/weapon/reagent_containers/glass/beaker)
	other.reagents.add_reagent(INAPROVALINE, 30)
	press(master, list("electrolyze" = "\ref[locate(/datum/reagent/inaprovaline) in other.reagents.reagent_list]"))
	TEST_ASSERT_EQUAL(master.reagents.total_volume, 0, "The ChemMaster broke down a chemical that isn't in its beaker")
	press(master, list("electrolyze" = "\ref[locate(/datum/reagent/inaprovaline) in master.container.reagents.reagent_list]"))
	TEST_ASSERT_EQUAL(master.reagents.total_volume, 3, "The ChemMaster could not break down the chemical in its beaker")

/datum/unit_test/object_references/exosuit/start()
	var/obj/mecha/working/ripley/exosuit = allocate(/obj/mecha/working/ripley)
	var/obj/mecha/working/ripley/other = allocate(/obj/mecha/working/ripley)
	var/obj/item/mecha_parts/mecha_equipment/own = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill)
	own.attach(exosuit)
	var/obj/item/mecha_parts/mecha_equipment/foreign = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill)
	foreign.attach(other)
	exosuit.selected = null
	user = allocate(/mob/living/carbon/human, exosuit)
	exosuit.occupant = user
	press(exosuit, list("select_equip" = "\ref[foreign]"))
	TEST_ASSERT_NULL(exosuit.selected, "An exosuit's driver took up the equipment of another one")
	press(exosuit, list("select_equip" = "\ref[own]"))
	exosuit.occupant = null
	user.forceMove(run_loc_bottom_left)
	TEST_ASSERT_EQUAL(exosuit.selected, own, "An exosuit's driver could not take up its equipment")

/datum/unit_test/object_references/exosuit_maintenance/start()
	var/obj/mecha/working/ripley/exosuit = allocate(/obj/mecha/working/ripley)
	exosuit.maint_access = TRUE
	exosuit.add_req_access = TRUE
	exosuit.operation_req_access = list()
	var/mob/living/carbon/human/engineer = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/card/id/id_card = allocate(/obj/item/weapon/card/id)
	id_card.access = list(access_engine_minor, access_robotics)
	engineer.put_in_hands(id_card)
	var/obj/item/weapon/card/id/other_card = allocate(/obj/item/weapon/card/id, get_test_turf(0, 5))
	other_card.access = list(access_captain)
	press(exosuit, list("maint_access" = "1", "user" = "\ref[engineer]", "id_card" = "\ref[id_card]"))
	TEST_ASSERT_EQUAL(exosuit.state, 0, "Someone without a card started the maintenance protocol")
	press(exosuit, list("add_all_req_access" = "1", "user" = "\ref[engineer]", "id_card" = "\ref[other_card]"), engineer)
	TEST_ASSERT_EQUAL(length(exosuit.operation_req_access), 0, "Someone added the access of a card they don't have")
	press(exosuit, list("maint_access" = "1", "user" = "\ref[engineer]", "id_card" = "\ref[id_card]"), engineer)
	TEST_ASSERT_EQUAL(exosuit.state, 1, "Someone with a card could not start the maintenance protocol")
	press(exosuit, list("add_req_access" = "[access_robotics]", "user" = "\ref[engineer]", "id_card" = "\ref[id_card]"), engineer)
	press(exosuit, list("add_all_req_access" = "1", "user" = "\ref[engineer]", "id_card" = "\ref[id_card]"), engineer)
	TEST_ASSERT_EQUAL(length(exosuit.operation_req_access), 2, "Someone could not add the access of their card, once each")
	engineer.swap_hand()
	press(exosuit, list("maint_access" = "1", "user" = "\ref[engineer]", "id_card" = "\ref[id_card]"), engineer)
	TEST_ASSERT_EQUAL(exosuit.state, 0, "Someone with a card in their other hand could not end the maintenance protocol")
	var/mob/living/carbon/human/passenger = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/card/id/passenger_card = allocate(/obj/item/weapon/card/id)
	passenger_card.access = list(access_maint_tunnels)
	passenger.put_in_hands(passenger_card)
	press(exosuit, list("maint_access" = "1", "user" = "\ref[passenger]", "id_card" = "\ref[passenger_card]"), passenger)
	TEST_ASSERT_EQUAL(exosuit.state, 0, "Someone whose card lacks the access started the maintenance protocol")

/datum/unit_test/object_references/volunteers/start()
	var/obj/item/alien_embryo/embryo = allocate(/obj/item/alien_embryo, allocate(/mob/living/carbon/human))
	var/mob/dead/observer/volunteer = allocate(/mob/dead/observer)
	var/mob/dead/observer/other = allocate(/mob/dead/observer)
	embryo.ghost_volunteers += volunteer
	press(embryo, list("signup" = "\ref[volunteer]"), other)
	TEST_ASSERT(volunteer in embryo.ghost_volunteers, "A ghost withdrew another one")
	press(embryo, list("signup" = "\ref[volunteer]"), volunteer)
	TEST_ASSERT(!(volunteer in embryo.ghost_volunteers), "A ghost could not withdraw")

/datum/unit_test/object_references/automation/start()
	var/obj/machinery/computer/general_air_control/atmos_automation/console = allocate(/obj/machinery/computer/general_air_control/atmos_automation)
	var/datum/automation/object_reference_test/own = allocate(/datum/automation/object_reference_test, console)
	var/datum/automation/object_reference_test/foreign = allocate(/datum/automation/object_reference_test, console)
	var/datum/automation/and/statement = allocate(/datum/automation/and, console)
	var/datum/automation/if_statement/if_statement = allocate(/datum/automation/if_statement, console)
	console.automations += own
	statement.children += own
	if_statement.children_else += own
	for(var/datum/menu in list(console, statement, if_statement))
		press(menu, list("reset" = "\ref[foreign]"))
		TEST_ASSERT_EQUAL(foreign.resets, 0, "[menu.type] reset an automation it doesn't have")
		own.resets = 0
		press(menu, list("reset" = "\ref[own]"))
		TEST_ASSERT_EQUAL(own.resets, 1, "[menu.type] could not reset its automation")

/datum/unit_test/object_references/pulse_demon/start()
	allocate(/obj/structure/cable) // It dies without power to stand on
	var/mob/living/simple_animal/hostile/pulse_demon/demon = allocate(/mob/living/simple_animal/hostile/pulse_demon)
	demon.charge = 1000000
	var/spell/pulse_demon/foreign = allocate(/spell/pulse_demon)
	press(demon, list("buy" = "1", "spell" = "\ref[foreign]"), demon)
	TEST_ASSERT(!(foreign in demon.spell_list), "A pulse demon bought an ability that isn't for sale")
	var/spell/pulse_demon/own = demon.possible_spells[1]
	press(demon, list("buy" = "1", "spell" = "\ref[own]"), demon)
	TEST_ASSERT(own in demon.spell_list, "A pulse demon could not buy an ability")

/datum/unit_test/object_references/implants/start()
	var/obj/machinery/computer/prisoner/console = allocate(/obj/machinery/computer/prisoner)
	var/obj/item/weapon/implant/chem/implant = allocate(/obj/item/weapon/implant/chem, allocate(/mob/living/carbon/human))
	implant.imp_in = implant.loc
	implant.reagents.add_reagent(WATER, 20)
	press(console, list("inject5" = "\ref[implant]"))
	TEST_ASSERT_EQUAL(implant.reagents.total_volume, 20, "A locked console used an implant")
	console.screen = 1
	press(console, list("inject5" = "\ref[implant]"))
	TEST_ASSERT_EQUAL(implant.reagents.total_volume, 15, "The console could not use an implant")

/datum/unit_test/object_references/pathogens/start()
	var/obj/machinery/computer/med_data/console = allocate(/obj/machinery/computer/med_data)
	console.authenticated = "Test"
	var/datum/data/record/crew = allocate(/datum/data/record)
	crew.fields = list("id" = "1", "sub" = "2", "danger" = "Unknown")
	var/datum/data/record/pathogen = allocate(/datum/data/record)
	pathogen.fields = list("id" = "link", "sub" = "test", "danger" = "Unknown", "name" = "Test")
	virusDB["link-test"] = pathogen
	press(console, list("field" = "del_vir", "del_vir" = "\ref[crew]"))
	TEST_ASSERT(!QDELETED(crew), "The console deleted a record that isn't a pathogen's")
	press(console, list("danger_vir" = "safe", "edit_vir" = "\ref[pathogen]"))
	TEST_ASSERT_EQUAL(pathogen.fields["danger"], "Safe", "The console could not change a pathogen's record")
	press(console, list("field" = "del_vir", "del_vir" = "\ref[pathogen]"))
	TEST_ASSERT(QDELETED(pathogen), "The console could not delete a pathogen's record")
	press(console, list("vir" = "\ref[pathogen]")) // It must not runtime

/datum/unit_test/object_references/hydro_hud/start()
	user = allocate(/mob/living/carbon/human)
	var/obj/item/clothing/glasses/hud/hydro/glasses = allocate(/obj/item/clothing/glasses/hud/hydro)
	var/obj/item/weapon/storage/bag/plants/bag = allocate(/obj/item/weapon/storage/bag/plants, user)
	var/obj/item/seeds/seeds = allocate(/obj/item/seeds, bag)
	seeds.seed = SSplant.seeds[SSplant.seeds[1]]
	press(glasses, list("scan" = "\ref[seeds]"))
	TEST_ASSERT_NOTNULL(glasses.my_analyzer.form_title, "The hydroHUD could not scan seeds in a bag")
	glasses.my_analyzer.form_title = null
	seeds.forceMove(get_test_turf(8, 8))
	press(glasses, list("scan" = "\ref[seeds]"))
	TEST_ASSERT_NULL(glasses.my_analyzer.form_title, "The hydroHUD scanned seeds that are out of view")

/datum/unit_test/object_references/pda_photo/start()
	user = allocate(/mob/living/carbon/human)
	var/obj/item/device/pda/pda = allocate(/obj/item/device/pda, user)
	var/datum/pda_app/messenger/messenger = locate(/datum/pda_app/messenger) in pda.applications
	var/obj/item/weapon/photo/object_reference_test/photo = allocate(/obj/item/weapon/photo/object_reference_test)
	press(messenger, list("choice" = "viewPhoto", "image" = "\ref[photo]", "skiprefresh" = "1"))
	TEST_ASSERT_EQUAL(photo.times_shown, 0, "A PDA showed a photo nobody sent to it")
	messenger.received_photos += makeweakref(photo)
	press(messenger, list("choice" = "viewPhoto", "image" = "\ref[photo]", "skiprefresh" = "1"))
	TEST_ASSERT_EQUAL(photo.times_shown, 1, "A PDA could not show a photo that was sent to it")

// A link only does something for someone who could use the window it is in.

/obj/machinery/link_check_test
	var/presses = 0

/obj/machinery/link_check_test/Topic(href, href_list)
	if(..())
		return
	if(href_list["press"])
		presses++

/obj/item/link_check_test
	var/presses = 0

/obj/item/link_check_test/Topic(href, href_list)
	if(..())
		return
	if(href_list["press"])
		presses++

// Counts how often it was shown to someone.
/obj/item/weapon/paper/link_check_test
	var/reads = 0

/obj/item/weapon/paper/link_check_test/show_text(mob/user, links = FALSE, starred = FALSE)
	reads++

/datum/unit_test/link_checks
	abstract_type = /datum/unit_test/link_checks
	var/mob/living/carbon/human/near
	var/mob/living/carbon/human/far

/datum/unit_test/link_checks/proc/press(mob/user, datum/target, list/href_list)
	usr = user
	target.Topic("", href_list)
	usr = null

// Sends the link as someone out of reach, someone out cold, and someone who can use the window.
// Only the last may change the variable.
/datum/unit_test/link_checks/proc/check(datum/target, list/href_list, variable, held = FALSE)
	if(!near)
		near = allocate(/mob/living/carbon/human)
		far = allocate(/mob/living/carbon/human, get_test_turf(0, 5))
	if(held)
		var/obj/item/I = target
		I.forceMove(near)
	var/before = target.vars[variable]
	var/link = "[target.type] [json_encode(href_list)]"
	press(far, target, href_list)
	TEST_ASSERT_EQUAL(target.vars[variable], before, "[link] worked from out of reach")
	near.stat = UNCONSCIOUS
	press(near, target, href_list)
	near.stat = CONSCIOUS
	TEST_ASSERT_EQUAL(target.vars[variable], before, "[link] worked for someone out cold")
	press(near, target, href_list)
	TEST_ASSERT(target.vars[variable] != before, "[link] did nothing for someone next to it")

/datum/unit_test/link_checks/shared/start()
	for(var/type in list(/obj/machinery/link_check_test, /obj/item/link_check_test))
		check(allocate(type), list("press" = "1"), "presses")
		check(allocate(type), list("press" = "1", "close" = "1"), "presses")
		check(allocate(type), list("press" = "1", "close" = "press"), "presses")

/datum/unit_test/link_checks/close/start()
	TEST_ASSERT(is_close_link(list("close" = "1")), "The link of a closed window is not a close link")
	TEST_ASSERT(is_close_link(list("src" = "a", "close" = "1")), "The link of a close button is not a close link")
	TEST_ASSERT(!is_close_link(list("src" = "a")), "A link that doesn't close anything is a close link")
	TEST_ASSERT(!is_close_link(list("src" = "a", "close" = "Clown")), "A link that closes a job is a close link")

/datum/unit_test/link_checks/machines/start()
	check(allocate(/obj/structure/turret/gun_turret), list("scan_range" = "-1"), "scan_range")
	check(allocate(/obj/machinery/replicator), list("activate" = "1"), "icon_state")
	var/obj/machinery/computer/arcade/arcade = allocate(/obj/machinery/computer/arcade)
	check(arcade.game, list("charge" = "1"), "temp")
	var/obj/machinery/computer/general_air_control/atmos_automation/console = allocate(/obj/machinery/computer/general_air_control/atmos_automation)
	check(allocate(/datum/automation/set_valve_state, console), list("set_state" = "1"), "state")
	check(allocate(/datum/automation/set_cooler_state, console), list("set_state" = "1"), "state")
	check(allocate(/datum/automation/set_passive_gate_state, console), list("set_state" = "1"), "state")
	check(allocate(/datum/automation/set_tvalve_state, console), list("set_state" = "1"), "state")
	check(allocate(/datum/automation/set_conditional_valve_status, console), list("set_enable" = "1"), "enable")
	var/obj/machinery/computer/HolodeckControl/holodeck = allocate(/obj/machinery/computer/HolodeckControl)
	var/holopeople_enabled = holodeck.holopeople_enabled
	press(near, holodeck, list("toggle_holopeople" = "1"))
	TEST_ASSERT_EQUAL(holodeck.holopeople_enabled, holopeople_enabled, "Someone who is not an admin ghost toggled advanced holograms")

/datum/unit_test/link_checks/items/start()
	var/obj/item/device/eftpos/eftpos = allocate(/obj/item/device/eftpos)
	eftpos.linked_account = allocate(/datum/money_account)
	check(eftpos, list("choice" = "toggle_lock"), "transaction_locked")
	var/obj/item/device/depth_scanner/scanner = allocate(/obj/item/device/depth_scanner)
	scanner.positive_locations += allocate(/datum/depth_scan)
	check(scanner, list("select" = "1"), "current")
	check(allocate(/obj/item/device/beacon_locator), list("freq" = "2"), "frequency")
	var/obj/item/weapon/gun/dartgun/dartgun = allocate(/obj/item/weapon/gun/dartgun)
	dartgun.cartridge = allocate(/obj/item/weapon/dart_cartridge, dartgun)
	check(dartgun, list("eject_cart" = "1"), "cartridge")
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)
	paper.img = allocate(/obj/item/weapon/photo, paper)
	check(paper, list("picture" = "1"), "img")
	check(allocate(/obj/item/device/rcd/matter/engineering), list("clear_images" = "1"), "loaded_clients", held = TRUE)
	var/obj/item/device/rcd/rpd/rpd = allocate(/obj/item/device/rcd/rpd)
	rpd.has_slimes = SLIME_YELLOW
	check(rpd, list("toggle_auto" = "1"), "autowrench", held = TRUE)
	rpd.has_slimes = SLIME_METAL
	check(rpd, list("toggle_multi" = "1"), "build_all", held = TRUE)
	rpd.has_slimes = SLIME_METAL|SLIME_YELLOW
	rpd.selected = allocate(/datum/rcd_schematic/paint_pipes, rpd) // Says it handled every link it gets.
	check(rpd, list("toggle_auto" = "1"), "autowrench", held = TRUE)
	check(rpd, list("toggle_multi" = "1"), "build_all", held = TRUE)
	check(allocate(/obj/item/device/rcd/borg/engineering), list("clear_images" = "1"), "loaded_clients", held = TRUE)

/datum/unit_test/link_checks/exosuit/start()
	var/obj/mecha/working/ripley/exosuit = allocate(/obj/mecha/working/ripley)
	var/obj/item/mecha_parts/mecha_equipment/tool/red/equipment = allocate(/obj/item/mecha_parts/mecha_equipment/tool/red, exosuit)
	var/mob/living/carbon/human/driver = allocate(/mob/living/carbon/human, exosuit)
	var/obj/item/device/rcd/matter/engineering/mech/rcd = equipment.RCD
	var/obj/item/device/rcd/rpd/mech/rpd = equipment.RPD
	rpd.has_slimes = SLIME_YELLOW
	var/clients = rcd.loaded_clients
	press(driver, rcd, list("clear_images" = "1"))
	TEST_ASSERT(rcd.loaded_clients != clients, "An exosuit's driver could not use its RCD's menu")
	press(driver, rpd, list("toggle_auto" = "1"))
	TEST_ASSERT_EQUAL(rpd.autowrench, 1, "An exosuit's driver could not use its RPD's menu")
	near = allocate(/mob/living/carbon/human)
	press(near, rpd, list("toggle_auto" = "1"))
	TEST_ASSERT_EQUAL(rpd.autowrench, 1, "Someone outside of an exosuit used its RPD's menu")

/datum/unit_test/link_checks/airlock_schematic/start()
	var/obj/item/device/rcd/matter/engineering/rcd = allocate(/obj/item/device/rcd/matter/engineering)
	rcd.forceMove(run_loc_bottom_left)
	var/datum/rcd_schematic/con_airlock/schematic = allocate(/datum/rcd_schematic/con_airlock, rcd)
	near = allocate(/mob/living/carbon/human)
	press(near, schematic, list("new_name" = "Closet"))
	TEST_ASSERT(schematic.selected_name != "Closet", "Someone without the RCD used its menu")
	rcd.forceMove(near)
	press(near, schematic, list("new_name" = "Closet"))
	TEST_ASSERT_EQUAL(schematic.selected_name, "Closet", "The RCD's holder could not use its menu")

/datum/unit_test/link_checks/storage/start()
	near = allocate(/mob/living/carbon/human)
	far = allocate(/mob/living/carbon/human, get_test_turf(0, 5))
	var/obj/structure/noticeboard/board = allocate(/obj/structure/noticeboard)
	var/obj/item/weapon/paper/link_check_test/paper = allocate(/obj/item/weapon/paper/link_check_test, board)
	press(far, board, list("read" = "\ref[paper]"))
	TEST_ASSERT_EQUAL(paper.reads, 0, "Someone out of reach read a paper on the noticeboard")
	press(far, board, list("remove" = "\ref[paper]"))
	TEST_ASSERT_EQUAL(paper.loc, board, "Someone out of reach took a paper off the noticeboard")
	near.stunned = 10
	press(near, board, list("read" = "\ref[paper]"))
	TEST_ASSERT_EQUAL(paper.reads, 0, "Someone stunned read a paper on the noticeboard")
	press(near, board, list("remove" = "\ref[paper]"))
	TEST_ASSERT_EQUAL(paper.loc, board, "Someone stunned took a paper off the noticeboard")
	near.stunned = 0
	press(near, board, list("read" = "\ref[paper]"))
	TEST_ASSERT_EQUAL(paper.reads, 1, "A paper on the noticeboard could not be read")
	press(near, board, list("remove" = "\ref[paper]"))
	TEST_ASSERT(paper.loc != board, "A paper could not be taken off the noticeboard")
	var/obj/structure/filingcabinet/cabinet = allocate(/obj/structure/filingcabinet)
	paper.forceMove(cabinet)
	near.stat = UNCONSCIOUS
	press(near, cabinet, list("retrieve" = "\ref[paper]"))
	near.stat = CONSCIOUS
	TEST_ASSERT_EQUAL(paper.loc, cabinet, "Someone out cold took a paper out of the filing cabinet")
	press(near, cabinet, list("retrieve" = "\ref[paper]"))
	TEST_ASSERT(paper.loc != cabinet, "A paper could not be taken out of the filing cabinet")

// These windows belong to one mob.
/datum/unit_test/link_checks/own_window/start()
	near = allocate(/mob/living/carbon/human)
	far = allocate(/mob/living/carbon/human, get_test_turf(0, 5))
	near.machine = allocate(/obj/machinery/link_check_test)
	press(far, near, list("mach_close" = "test"))
	TEST_ASSERT_NOTNULL(near.machine, "Someone closed the window of someone else")
	press(near, near, list("mach_close" = "test"))
	TEST_ASSERT_NULL(near.machine, "Someone could not close their own window")
	var/mob/living/simple_animal/hostile/pulse_demon/demon = allocate(/mob/living/simple_animal/hostile/pulse_demon)
	var/before = demon.show_desc
	press(near, demon, list("desc" = "1"))
	TEST_ASSERT_EQUAL(demon.show_desc, before, "Someone used the ability menu of a pulse demon")
	press(demon, demon, list("desc" = "1"))
	TEST_ASSERT(demon.show_desc != before, "A pulse demon could not use its ability menu")

// What only a cyborg or an AI can use.
/datum/unit_test/link_checks/silicons/start()
	near = allocate(/mob/living/carbon/human)
	var/obj/item/device/radio/borg/radio = allocate(/obj/item/device/radio/borg)
	var/before = radio.subspace_transmission
	press(near, radio, list("mode" = "1"))
	TEST_ASSERT_EQUAL(radio.subspace_transmission, before, "Someone changed the radio of a cyborg")
	radio.forceMove(near)
	press(near, radio, list("mode" = "1"))
	TEST_ASSERT(radio.subspace_transmission != before, "A cyborg could not change its radio")
	var/obj/machinery/door/airlock/airlock = allocate(/obj/machinery/door/airlock)
	press(near, airlock, list("hack" = "1"))
	TEST_ASSERT_EQUAL(airlock.aiHacking, 0, "Someone who is not an AI hacked an airlock")

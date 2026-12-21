// Parity tests for the windows converted from NanoUI to TGUI: every ui_act action the old Topic handled, plus the refusal paths. Prompts return null headless, so only the cancel path is driven.

/// Creates the throwaway tgui datum that ui_act needs (it bails unless the UI is interactive).
/datum/unit_test/proc/parity_ui(mob/user, datum/target, interface)
	return allocate(/datum/tgui, user, target, interface, interface)

// TEST_ASSERT* returns from start() on a failure, so a test that sets the global usr would skip
// its own "usr = null" and leak a mob into every test after it. Teardown always clears it.
/datum/unit_test/parity_a
	abstract_type = /datum/unit_test/parity_a

/datum/unit_test/parity_a/Destroy()
	usr = null
	return ..()


// can_use() refuses every mob without a connected client, and a headless test
// cannot create one, so the window tests run with the distance/consciousness gate
// stubbed and the gate itself is pinned separately below.
/obj/machinery/power/apc/unit_test
	var/mock_can_use = TRUE

/obj/machinery/power/apc/unit_test/can_use(mob/user, loud = 0)
	if(mock_can_use)
		return TRUE
	return ..()

// The test area already has an APC, and initialize() deletes a second one in the same area.
// These tests only drive the window, so this one doesn't register with the area.
/obj/machinery/power/apc/unit_test/initialize()
	return

/datum/unit_test/parity_a/apc/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/power/apc/unit_test/apc = allocate(/obj/machinery/power/apc/unit_test)
	var/datum/tgui/ui = parity_ui(user, apc, "Apc")
	usr = user
	apc.stat = 0
	apc.locked = FALSE
	if(apc.cell)
		apc.cell.charge = apc.cell.maxcharge

	var/before = apc.coverlocked
	apc.ui_act("lock", list(), ui)
	TEST_ASSERT_EQUAL(apc.coverlocked, !before, "")

	before = apc.operating
	apc.ui_act("breaker", list(), ui)
	TEST_ASSERT_EQUAL(apc.operating, !before, "")

	before = apc.chargemode
	apc.ui_act("cmode", list(), ui)
	TEST_ASSERT_EQUAL(apc.chargemode, !before, "")
	apc.chargemode = TRUE
	apc.charging = 1
	apc.ui_act("cmode", list(), ui)
	TEST_ASSERT_EQUAL(apc.chargemode, FALSE, "")
	TEST_ASSERT_EQUAL(apc.charging, 0, "")

	// set_channel: 3 = auto, 2 = on, 1 = off; with a charged cell setsubsystem maps 1 to 0
	apc.ui_act("set_channel", list("channel" = "eqp", "value" = 3), ui)
	TEST_ASSERT_EQUAL(apc.equipment, 3, "")
	apc.ui_act("set_channel", list("channel" = "lgt", "value" = 2), ui)
	TEST_ASSERT_EQUAL(apc.lighting, 2, "")
	apc.ui_act("set_channel", list("channel" = "env", "value" = 1), ui)
	TEST_ASSERT_EQUAL(apc.environ, 0, "")
	TEST_ASSERT_EQUAL(apc.ui_act("set_channel", list("channel" = "bogus", "value" = 2), ui), FALSE, "")

	apc.ui_act("occupyapc", list(), ui)
	apc.ui_act("overload", list(), ui)

	apc.locked = TRUE
	apc.ui_act("toggleaccess", list(), ui)
	TEST_ASSERT_EQUAL(apc.locked, TRUE, "")

	var/mob/living/silicon/silicon = allocate(/mob/living/silicon)
	usr = silicon
	apc.ui_act("toggleaccess", list(), ui)
	TEST_ASSERT_EQUAL(apc.locked, FALSE, "")
	apc.emagged = TRUE
	apc.ui_act("toggleaccess", list(), ui)
	TEST_ASSERT_EQUAL(apc.locked, FALSE, "")

	usr = user
	apc.emagged = FALSE
	apc.locked = TRUE
	before = apc.coverlocked
	apc.ui_act("lock", list(), ui)
	TEST_ASSERT_EQUAL(apc.coverlocked, before, "")

	apc.mock_can_use = FALSE
	apc.locked = FALSE
	before = apc.coverlocked
	apc.ui_act("lock", list(), ui)
	TEST_ASSERT_EQUAL(apc.coverlocked, before, "")

	usr = null

// The real gate refuses a mob with no client, which is what a headless test has.
/datum/unit_test/parity_a/apc_can_use_refuses_clientless/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/power/apc/unit_test/apc = allocate(/obj/machinery/power/apc/unit_test)
	apc.mock_can_use = FALSE
	TEST_ASSERT_EQUAL(user.client, null, "The test mob has a client.")
	TEST_ASSERT_EQUAL(apc.can_use(user), 0, "The real can_use let a mob without a client use the APC.")


/datum/unit_test/parity_a/smes/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/power/battery/smes/smes = allocate(/obj/machinery/power/battery/smes)
	var/datum/tgui/ui = parity_ui(user, smes, "Smes")
	usr = user
	smes.stat = 0

	smes.chargemode = 0
	smes.ui_act("cmode", list("mode" = "auto"), ui)
	TEST_ASSERT_EQUAL(smes.chargemode, BATTERY_AUTO_CHARGE, "")
	smes.ui_act("cmode", list("mode" = "manual"), ui)
	TEST_ASSERT_EQUAL(smes.chargemode, BATTERY_MANUAL_CHARGE, "")
	smes.charging = 1
	smes.ui_act("cmode", list("mode" = "off"), ui)
	TEST_ASSERT_EQUAL(smes.chargemode, BATTERY_NO_CHARGE, "")
	TEST_ASSERT_EQUAL(smes.charging, FALSE, "")

	var/before = smes.online
	smes.ui_act("online", list(), ui)
	TEST_ASSERT_EQUAL(smes.online, !before, "")

	smes.max_input = 30000
	smes.ui_act("input", list("mode" = "max"), ui)
	TEST_ASSERT_EQUAL(smes.chargelevel, 30000, "")
	smes.ui_act("input", list("mode" = "min"), ui)
	TEST_ASSERT_EQUAL(smes.chargelevel, 0, "")

	// input set: the prompt returns null headless, which is a cancel: nothing changes
	smes.chargelevel = 5000
	smes.ui_act("input", list("mode" = "set"), ui)
	TEST_ASSERT_EQUAL(smes.chargelevel, 5000, "Cancelling the SMES input prompt changed the input level.")

	smes.max_output = 30000
	smes.ui_act("output", list("mode" = "max"), ui)
	TEST_ASSERT_EQUAL(smes.outputlevel, 30000, "")
	smes.ui_act("output", list("mode" = "min"), ui)
	TEST_ASSERT_EQUAL(smes.outputlevel, 0, "")
	smes.outputlevel = 5000
	smes.ui_act("output", list("mode" = "set"), ui)
	TEST_ASSERT_EQUAL(smes.outputlevel, 5000, "Cancelling the SMES output prompt changed the output level.")

	smes.name_tag = "old"
	smes.ui_act("rename", list(), ui)
	TEST_ASSERT_EQUAL(smes.name_tag, "old", "")

	usr = null


/datum/unit_test/parity_a/ame/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/power/am_control_unit/ame = allocate(/obj/machinery/power/am_control_unit)
	var/datum/tgui/ui = parity_ui(user, ame, "Ame")
	usr = user
	ame.stat = 0

	TEST_ASSERT_EQUAL(ame.active, FALSE, "")
	ame.ui_act("togglestatus", list(), ui)
	TEST_ASSERT_EQUAL(ame.active, TRUE, "")
	ame.ui_act("togglestatus", list(), ui)
	TEST_ASSERT_EQUAL(ame.active, FALSE, "")

	ame.update_shield_icons = 0
	ame.ui_act("refreshicons", list(), ui)
	TEST_ASSERT_EQUAL(ame.update_shield_icons, 2, "")

	ame.fueljar = new /obj/item/weapon/am_containment(ame)
	ame.ui_act("ejectjar", list(), ui)
	TEST_ASSERT_EQUAL(ame.fueljar, null, "")

	ame.fuel_injection = 7
	ame.ui_act("set_strength", list(), ui)
	TEST_ASSERT_EQUAL(ame.fuel_injection, 7, "")

	// a returned prompt value is floored at 1 and capped at the named limit, and only
	// stored if the user still passes the gate the prompt blocked past
	TEST_ASSERT_EQUAL(ame.apply_fuel_injection(user, 0), TRUE, "An accepted value was refused.")
	TEST_ASSERT_EQUAL(ame.fuel_injection, 1, "An injection strength below 1 was stored.")
	ame.apply_fuel_injection(user, AME_MAX_FUEL_INJECTION + 500000)
	TEST_ASSERT_EQUAL(ame.fuel_injection, AME_MAX_FUEL_INJECTION, "An injection strength above the limit was stored.")
	user.stat = DEAD
	TEST_ASSERT_EQUAL(ame.apply_fuel_injection(user, 50), FALSE, "A dead user changed the injection strength.")
	TEST_ASSERT_EQUAL(ame.fuel_injection, AME_MAX_FUEL_INJECTION, "A dead user's value was stored.")
	user.stat = 0

	// refreshstability was never wired to a button in NanoUI and is gone
	TEST_ASSERT_EQUAL(ame.ui_act("refreshstability", list(), ui), FALSE, "")

	usr = null


/datum/unit_test/parity_a/rust_fuel_injector/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/power/rust_fuel_injector/injector = allocate(/obj/machinery/power/rust_fuel_injector)
	var/datum/tgui/ui = parity_ui(user, injector, "RustFuelInjector")
	usr = user
	injector.stat = 0
	injector.state = 2
	injector.locked = FALSE

	injector.id_tag = "tag1"
	injector.ui_act("modify_tag", list(), ui)
	TEST_ASSERT_EQUAL(injector.id_tag, "tag1", "")

	TEST_ASSERT_EQUAL(injector.attempt_activate, FALSE, "")
	injector.ui_act("toggle_injecting", list(), ui)
	TEST_ASSERT_EQUAL(injector.attempt_activate, TRUE, "")
	injector.ui_act("toggle_injecting", list(), ui)
	TEST_ASSERT_EQUAL(injector.attempt_activate, FALSE, "")

	TEST_ASSERT_EQUAL(injector.remote_access_enabled, TRUE, "")
	injector.ui_act("toggle_remote", list(), ui)
	TEST_ASSERT_EQUAL(injector.remote_access_enabled, FALSE, "")
	injector.ui_act("toggle_remote", list(), ui)
	TEST_ASSERT_EQUAL(injector.remote_access_enabled, TRUE, "")

	injector.fuel_usage = 0.1
	injector.active_power_usage = 500 + 1000 * 0.1
	injector.ui_act("fuel_usage", list(), ui)
	TEST_ASSERT_EQUAL(injector.fuel_usage, 0.1, "")

	TEST_ASSERT_EQUAL(injector.cur_assembly, null, "")
	injector.emergency_insert_ready = FALSE
	injector.ui_act("emergency_fuel_assembly", list(), ui)
	TEST_ASSERT_EQUAL(injector.emergency_insert_ready, TRUE, "")
	injector.ui_act("emergency_fuel_assembly", list(), ui)
	TEST_ASSERT_EQUAL(injector.emergency_insert_ready, FALSE, "")

	injector.ui_act("fuel_assembly", list(), ui)
	TEST_ASSERT_EQUAL(injector.cur_assembly, null, "")

	// update_extern was dead code with no button in NanoUI and is gone
	TEST_ASSERT_EQUAL(injector.ui_act("update_extern", list("update_extern" = "\ref[injector]"), ui), FALSE, "")

	injector.locked = TRUE
	var/remote_before = injector.remote_access_enabled
	TEST_ASSERT_EQUAL(injector.ui_act("toggle_remote", list(), ui), TRUE, "")
	TEST_ASSERT_EQUAL(injector.remote_access_enabled, remote_before, "")
	injector.locked = FALSE
	injector.state = 1
	TEST_ASSERT_EQUAL(injector.ui_act("toggle_remote", list(), ui), TRUE, "")
	TEST_ASSERT_EQUAL(injector.remote_access_enabled, remote_before, "")

	usr = null


/datum/unit_test/parity_a/shield_gen/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/shield_gen/gen = allocate(/obj/machinery/shield_gen)
	var/datum/tgui/ui = parity_ui(user, gen, "ShieldGenerator")
	usr = user
	gen.stat = 0

	// The limits live in file-local defines of shield_gen.dm, so read them off the
	// data the window itself shows.
	var/list/limits = gen.ui_data(user)
	var/min_radius = limits["min_field_radius"]
	var/max_radius = limits["max_field_radius"]
	var/min_rate = limits["min_strengthen_rate"]
	var/max_rate = limits["max_strengthen_rate"]
	var/min_cap = limits["min_field_strength_cap"]
	var/max_cap = limits["max_field_strength_cap"]

	TEST_ASSERT_EQUAL(gen.active, FALSE, "")
	gen.ui_act("toggle_active", list(), ui)
	TEST_ASSERT_EQUAL(gen.active, TRUE, "")
	gen.ui_act("toggle_active", list(), ui)
	TEST_ASSERT_EQUAL(gen.active, FALSE, "")

	gen.field_radius = min_radius
	gen.ui_act("adjust_field_radius", list("value" = -max_radius), ui)
	TEST_ASSERT_EQUAL(gen.field_radius, min_radius, "")
	gen.ui_act("adjust_field_radius", list("value" = max_radius), ui)
	TEST_ASSERT_EQUAL(gen.field_radius, max_radius, "")

	gen.field_radius = max_radius
	gen.ui_act("set_field_radius", list(), ui)
	TEST_ASSERT_EQUAL(gen.field_radius, max_radius, "Cancelling the radius prompt changed the radius.")

	gen.strengthen_rate = min_rate
	gen.ui_act("adjust_strengthen_rate", list("value" = -max_rate), ui)
	TEST_ASSERT_EQUAL(gen.strengthen_rate, min_rate, "")
	gen.ui_act("adjust_strengthen_rate", list("value" = max_rate), ui)
	TEST_ASSERT_EQUAL(gen.strengthen_rate, max_rate, "")

	gen.strengthen_rate = max_rate
	gen.ui_act("set_strengthen_rate", list(), ui)
	TEST_ASSERT_EQUAL(gen.strengthen_rate, max_rate, "Cancelling the rate prompt changed the rate.")

	gen.field_strength_cap = min_cap
	gen.ui_act("adjust_field_strength_cap", list("value" = -max_cap), ui)
	TEST_ASSERT_EQUAL(gen.field_strength_cap, min_cap, "")
	gen.ui_act("adjust_field_strength_cap", list("value" = max_cap), ui)
	TEST_ASSERT_EQUAL(gen.field_strength_cap, max_cap, "")

	gen.field_strength_cap = max_cap
	gen.ui_act("set_field_strength_cap", list(), ui)
	TEST_ASSERT_EQUAL(gen.field_strength_cap, max_cap, "Cancelling the cap prompt changed the cap.")

	gen.stat = BROKEN
	gen.field_radius = min_radius + 1
	gen.ui_act("set_field_radius", list(), ui)
	TEST_ASSERT_EQUAL(gen.field_radius, min_radius + 1, "")
	TEST_ASSERT_EQUAL(gen.ui_act("toggle_active", list(), ui), TRUE, "")

	usr = null


/datum/unit_test/parity_a/shield_cap/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/shield_capacitor/cap = allocate(/obj/machinery/shield_capacitor)
	var/datum/tgui/ui = parity_ui(user, cap, "ShieldCapacitor")
	usr = user
	cap.stat = 0

	// toggle_active is accepted; without a cable there is nothing to connect to, so
	// only the action being handled is asserted here.
	TEST_ASSERT_EQUAL(cap.ui_act("toggle_active", list(), ui), TRUE, "")
	cap.ui_act("toggle_active", list(), ui)
	TEST_ASSERT_EQUAL(cap.ui_act("toggle_active", list(), ui), TRUE, "")

	cap.charge_rate = cap.min_charge_rate
	cap.ui_act("adjust_charge_rate", list("value" = -cap.max_charge_rate), ui)
	TEST_ASSERT_EQUAL(cap.charge_rate, cap.min_charge_rate, "")
	cap.ui_act("adjust_charge_rate", list("value" = cap.max_charge_rate), ui)
	TEST_ASSERT_EQUAL(cap.charge_rate, cap.max_charge_rate, "")

	cap.charge_rate = cap.max_charge_rate
	cap.ui_act("set_charge_rate", list(), ui)
	TEST_ASSERT_EQUAL(cap.charge_rate, cap.max_charge_rate, "Cancelling the charge rate prompt changed the rate.")

	usr = null


/datum/unit_test/parity_a/supermatter_monitor/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/computer/supermatter/monitor = allocate(/obj/machinery/computer/supermatter)
	var/datum/tgui/ui = parity_ui(user, monitor, "SupermatterMonitor")
	usr = user
	monitor.stat = 0

	monitor.screen = FALSE
	monitor.ui_act("list", list(), ui)
	TEST_ASSERT_EQUAL(monitor.screen, TRUE, "")
	monitor.ui_act("list", list(), ui)
	TEST_ASSERT_EQUAL(monitor.screen, FALSE, "")

	TEST_ASSERT_EQUAL(monitor.ui_act("bogus", list(), ui), FALSE, "")

	usr = null


/datum/unit_test/parity_a/canister/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/portable_atmospherics/canister/canister = allocate(/obj/machinery/portable_atmospherics/canister)
	var/datum/tgui/ui = parity_ui(user, canister, "Canister")
	usr = user
	canister.stat = 0

	TEST_ASSERT_EQUAL(canister.valve_open, FALSE, "")
	canister.ui_act("toggle", list(), ui)
	TEST_ASSERT_EQUAL(canister.valve_open, TRUE, "")
	canister.ui_act("toggle", list(), ui)
	TEST_ASSERT_EQUAL(canister.valve_open, FALSE, "")

	canister.release_pressure = 500
	canister.ui_act("pressure_adj", list("value" = 100), ui)
	TEST_ASSERT_EQUAL(canister.release_pressure, 600, "")
	canister.release_pressure = 10 * ONE_ATMOSPHERE
	canister.ui_act("pressure_adj", list("value" = 1000), ui)
	TEST_ASSERT_EQUAL(canister.release_pressure, 10 * ONE_ATMOSPHERE, "")
	canister.release_pressure = ONE_ATMOSPHERE / 10
	canister.ui_act("pressure_adj", list("value" = -1000), ui)
	TEST_ASSERT_EQUAL(canister.release_pressure, ONE_ATMOSPHERE / 10, "")

	var/obj/item/weapon/tank/oxygen/tank = allocate(/obj/item/weapon/tank/oxygen)
	canister.holding = tank
	canister.ui_act("remove_tank", list(), ui)
	TEST_ASSERT_EQUAL(canister.holding, null, "")

	// relabel: the prompt returns null headless, so nothing is renamed
	canister.can_label = TRUE
	canister.name = "Canister: \[Air\]"
	canister.ui_act("relabel", list(), ui)
	TEST_ASSERT_EQUAL(canister.name, "Canister: \[Air\]", "")

	usr = null


/datum/unit_test/parity_a/portable_pump/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/portable_atmospherics/pump/pump = allocate(/obj/machinery/portable_atmospherics/pump)
	var/datum/tgui/ui = parity_ui(user, pump, "PortablePump")
	usr = user
	pump.stat = 0

	TEST_ASSERT_EQUAL(pump.on, FALSE, "")
	pump.ui_act("power", list(), ui)
	TEST_ASSERT_EQUAL(pump.on, TRUE, "")
	pump.ui_act("power", list(), ui)
	TEST_ASSERT_EQUAL(pump.on, FALSE, "")

	TEST_ASSERT_EQUAL(pump.direction_out, FALSE, "")
	pump.ui_act("direction", list(), ui)
	TEST_ASSERT_EQUAL(pump.direction_out, TRUE, "")

	pump.target_pressure = 500
	pump.ui_act("pressure_adj", list("value" = 100), ui)
	TEST_ASSERT_EQUAL(pump.target_pressure, 600, "")
	pump.ui_act("pressure_adj", list("value" = 100000), ui)
	TEST_ASSERT_EQUAL(pump.target_pressure, pump.pressuremax, "")
	pump.ui_act("pressure_adj", list("value" = -100000), ui)
	TEST_ASSERT_EQUAL(pump.target_pressure, pump.pressuremin, "")

	var/obj/item/weapon/tank/oxygen/tank = allocate(/obj/item/weapon/tank/oxygen)
	pump.holding = tank
	pump.ui_act("remove_tank", list(), ui)
	TEST_ASSERT_EQUAL(pump.holding, null, "")

	usr = null


/datum/unit_test/parity_a/portable_scrubber/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/portable_atmospherics/scrubber/scrubber = allocate(/obj/machinery/portable_atmospherics/scrubber)
	var/datum/tgui/ui = parity_ui(user, scrubber, "PortableScrubber")
	usr = user
	scrubber.stat = 0

	TEST_ASSERT_EQUAL(scrubber.on, FALSE, "")
	scrubber.ui_act("power", list(), ui)
	TEST_ASSERT_EQUAL(scrubber.on, TRUE, "")

	var/gas_id = XGM.noteworthy_gases[1]
	var/before = scrubber.scrubbed_gases[gas_id]
	scrubber.ui_act("scrub_toggle", list("id" = gas_id), ui)
	TEST_ASSERT_EQUAL(scrubber.scrubbed_gases[gas_id], !before, "")

	var/obj/item/weapon/tank/oxygen/tank = allocate(/obj/item/weapon/tank/oxygen)
	scrubber.holding = tank
	scrubber.ui_act("remove_tank", list(), ui)
	TEST_ASSERT_EQUAL(scrubber.holding, null, "")

	usr = null


/datum/unit_test/parity_a/vaporizer/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/vaporizer/vaporizer = allocate(/obj/machinery/vaporizer)
	var/datum/tgui/ui = parity_ui(user, vaporizer, "Vaporizer")
	usr = user
	vaporizer.stat = 0
	vaporizer.unlocked = TRUE

	TEST_ASSERT_EQUAL(vaporizer.on, FALSE, "")
	vaporizer.ui_act("toggle", list(), ui)
	TEST_ASSERT_EQUAL(vaporizer.on, TRUE, "")
	vaporizer.on = FALSE

	// set_mixrate / set_mixratio: the prompt returns null headless, which is a cancel
	vaporizer.mixrate = 7
	vaporizer.ui_act("set_mixrate", list(), ui)
	TEST_ASSERT_EQUAL(vaporizer.mixrate, 7, "Cancelling the mix rate prompt changed the rate.")
	vaporizer.mixratio = 55
	vaporizer.ui_act("set_mixratio", list(), ui)
	TEST_ASSERT_EQUAL(vaporizer.mixratio, 55, "Cancelling the mix ratio prompt changed the ratio.")

	vaporizer.screen = FALSE
	vaporizer.ui_act("prepare_dump", list(), ui)
	TEST_ASSERT_EQUAL(vaporizer.screen, FALSE, "")

	vaporizer.screen = TRUE
	vaporizer.ui_act("prepare_dump", list(), ui)
	TEST_ASSERT_EQUAL(vaporizer.screen, FALSE, "")

	vaporizer.screen = FALSE
	vaporizer.reagents.add_reagent("water", 10)
	var/volume_before = vaporizer.reagents.total_volume
	TEST_ASSERT_EQUAL(volume_before > 0, TRUE, "")
	vaporizer.ui_act("dump_contents", list(), ui)
	TEST_ASSERT_EQUAL(vaporizer.reagents.total_volume, volume_before, "")
	vaporizer.screen = TRUE
	vaporizer.ui_act("dump_contents", list(), ui)
	TEST_ASSERT_EQUAL(vaporizer.reagents.total_volume, 0, "")
	TEST_ASSERT_EQUAL(vaporizer.screen, FALSE, "")

	// force runs the reaction; nothing to react with, so it just returns
	vaporizer.ui_act("force", list(), ui)

	vaporizer.on = TRUE
	vaporizer.ui_act("collapse", list(), ui)
	TEST_ASSERT_EQUAL(vaporizer.loc, run_loc_bottom_left, "")

	vaporizer.unlocked = FALSE
	vaporizer.on = FALSE
	var/before = vaporizer.on
	vaporizer.ui_act("toggle", list(), ui)
	TEST_ASSERT_EQUAL(vaporizer.on, before, "")

	usr = null


/datum/unit_test/parity_a/area_atmos/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/computer/area_atmos/computer = allocate(/obj/machinery/computer/area_atmos)
	var/datum/tgui/ui = parity_ui(user, computer, "AreaAtmosComputer")
	usr = user
	computer.stat = 0

	var/obj/machinery/portable_atmospherics/scrubber/huge/huge = allocate(/obj/machinery/portable_atmospherics/scrubber/huge)
	huge.on = FALSE

	TEST_ASSERT_EQUAL(computer.ui_act("refresh", list(), ui), TRUE, "")
	TEST_ASSERT_EQUAL(length(computer.connectedscrubbers), 1, "")

	computer.ui_act("toggle", list("id" = huge.id), ui)
	TEST_ASSERT_EQUAL(huge.on, TRUE, "")
	computer.ui_act("toggle", list("id" = huge.id), ui)
	TEST_ASSERT_EQUAL(huge.on, FALSE, "")

	TEST_ASSERT_EQUAL(computer.ui_act("toggle", list("id" = 9999), ui), FALSE, "")

	usr = null


/datum/unit_test/parity_a/air_alarm/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/alarm/alarm = allocate(/obj/machinery/alarm)
	var/datum/tgui/ui = parity_ui(user, alarm, "AirAlarm")
	usr = user
	alarm.stat = 0
	alarm.buildstage = 2
	alarm.shorted = 0
	alarm.config = new /datum/airalarm_configuration

	alarm.locked = TRUE
	alarm.ui_act("screen", list("screen" = 3), ui)
	TEST_ASSERT_EQUAL(alarm.screen, 3, "")
	alarm.ui_act("screen", list("screen" = 1), ui)
	TEST_ASSERT_EQUAL(alarm.screen, 1, "")

	var/before = alarm.alarmActivated
	alarm.ui_act("atmos_alarm", list(), ui)
	TEST_ASSERT_EQUAL(alarm.alarmActivated, before, "")

	alarm.locked = FALSE
	alarm.ui_act("atmos_alarm", list(), ui)
	TEST_ASSERT_EQUAL(alarm.alarmActivated, TRUE, "")
	alarm.ui_act("atmos_reset", list(), ui)
	TEST_ASSERT_EQUAL(alarm.alarmActivated, FALSE, "")

	alarm.ui_act("rcon", list("rcon" = RCON_NO), ui)
	TEST_ASSERT_EQUAL(alarm.rcon_setting, RCON_NO, "")
	alarm.ui_act("rcon", list("rcon" = RCON_AUTO), ui)
	TEST_ASSERT_EQUAL(alarm.rcon_setting, RCON_AUTO, "")

	alarm.ui_act("mode", list("mode" = AALARM_MODE_OFF), ui)
	TEST_ASSERT_EQUAL(alarm.mode, AALARM_MODE_OFF, "")
	alarm.ui_act("mode", list("mode" = AALARM_MODE_SCRUBBING), ui)
	TEST_ASSERT_EQUAL(alarm.mode, AALARM_MODE_SCRUBBING, "")

	before = alarm.cycle_after_preset
	alarm.ui_act("toggle_cycle_after_preset", list(), ui)
	TEST_ASSERT_EQUAL(alarm.cycle_after_preset, !before, "")

	alarm.preset_key = "Human"
	alarm.ui_act("preset", list("preset" = "Vox"), ui)
	TEST_ASSERT_EQUAL(alarm.preset_key, "Vox", "")
	alarm.ui_act("preset", list("preset" = "Nonexistent"), ui)
	TEST_ASSERT_EQUAL(alarm.preset_key, "Vox", "")

	before = alarm.auto_suppress
	alarm.ui_act("auto_suppress", list(), ui)
	TEST_ASSERT_EQUAL(alarm.auto_suppress, !before, "")

	var/area/alarm_area = get_area(alarm)
	alarm_area.doors_overridden = FALSE
	alarm.ui_act("enable_override", list(), ui)
	TEST_ASSERT_EQUAL(alarm_area.doors_overridden, 1, "")
	alarm.ui_act("disable_override", list(), ui)
	TEST_ASSERT_EQUAL(alarm_area.doors_overridden, 0, "")

	TEST_ASSERT_EQUAL(alarm.ui_act("reset_thresholds", list(), ui), TRUE, "")

	alarm.config.target_temperature = 293.15
	alarm.ui_act("temperature", list(), ui)
	TEST_ASSERT_EQUAL(alarm.config.target_temperature, 293.15, "")

	alarm.set_threshold("pressure", 1, 123)
	var/old_threshold = alarm.config.pressure_threshold.min_2()
	alarm.ui_act("command", list("command" = "set_threshold", "env" = "pressure", "var" = 1), ui)
	TEST_ASSERT_EQUAL(alarm.config.pressure_threshold.min_2(), old_threshold, "")

	// command without an explicit value prompts; cancel sends nothing, so it is a no-op
	TEST_ASSERT_EQUAL(alarm.ui_act("command", list("id_tag" = "vent1", "command" = "power"), ui), TRUE, "")

	// set_threshold is clamped the same way the old code clamped it
	alarm.set_threshold("pressure", 1, 100000)
	TEST_ASSERT_EQUAL(alarm.config.pressure_threshold.min_2(), 50 * ONE_ATMOSPHERE, "")
	alarm.set_threshold("oxygen", 1, 100000)
	TEST_ASSERT_EQUAL(alarm.config.gas_thresholds["oxygen"].min_2(), 200, "")

	usr = null


/datum/unit_test/parity_a/atmos_control/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/computer/atmoscontrol/computer = allocate(/obj/machinery/computer/atmoscontrol)
	var/datum/tgui/ui = parity_ui(user, computer, "AtmosControl")
	usr = user
	computer.stat = 0

	// Presets are global; snapshot and restore so this test cannot leak into others.
	var/list/saved_presets = airalarm_presets.Copy()

	computer.ui_act("set_screen", list("set_screen" = 3), ui)
	TEST_ASSERT_EQUAL(computer.screen, 3, "")	// ACA_SCREEN_BSCAPVIEW, a file-local define
	computer.ui_act("set_screen", list("set_screen" = 1), ui)
	TEST_ASSERT_EQUAL(computer.screen, 1, "")	// ACA_SCREEN_DETAILSVIEW
	computer.ui_act("show_map", list("show_map" = 1), ui)
	TEST_ASSERT_EQUAL(computer.show_map, TRUE, "")
	computer.ui_act("show_map", list("show_map" = 0), ui)
	TEST_ASSERT_EQUAL(computer.show_map, FALSE, "")

	// map z level is kept on the server, like the old NanoUI map config was, and the
	// window reads it back from its own data
	computer.ui_act("mapZLevel", list("mapZLevel" = 1), ui)
	TEST_ASSERT_EQUAL(computer.ui_data(user)["map_z"], 1, "")
	computer.ui_act("mapZLevel", list("mapZLevel" = 99), ui)
	TEST_ASSERT_EQUAL(computer.ui_data(user)["map_z"], 1, "")
	computer.ui_act("mapZLevel", list("mapZLevel" = 0), ui)
	TEST_ASSERT_EQUAL(computer.ui_data(user)["map_z"], 1, "")
	var/list/listed_levels = get_nanoui_map_zlevels()
	TEST_ASSERT_NOTNULL(listed_levels[1], "The tracker map lists no z level.")
	for(var/z in 1 to world.maxz)
		if(!(z in listed_levels))
			computer.ui_act("mapZLevel", list("mapZLevel" = z), ui)
			TEST_ASSERT_EQUAL(computer.ui_data(user)["map_z"], 1, "An unlisted z level was accepted.")
	computer.ui_act("mapZLevel", list("mapZLevel" = listed_levels[1] + 0.5), ui)
	TEST_ASSERT_EQUAL(computer.ui_data(user)["map_z"], 1, "A fractional z level was accepted.")

	TEST_ASSERT_EQUAL(computer.log_in_id, null, "")
	computer.ui_act("login", list(), ui)
	TEST_ASSERT_EQUAL(computer.log_in_id, null, "")
	var/obj/item/weapon/card/id/id = allocate(/obj/item/weapon/card/id)
	id.access = list(access_ce, access_atmospherics)
	user.put_in_hands(id)
	computer.ui_act("login", list(), ui)
	TEST_ASSERT_EQUAL(computer.log_in_id, id, "")

	computer.ui_act("select_preset", list("select_preset" = "Human"), ui)
	TEST_ASSERT_EQUAL(computer.selected_preset.name, "Human", "")

	var/preset_count = length(airalarm_presets)
	computer.ui_act("add_preset", list(), ui)
	TEST_ASSERT_EQUAL(length(airalarm_presets), preset_count, "")

	var/old_preset_threshold = computer.selected_preset.pressure_threshold.min_2()
	computer.ui_act("set_preset_setting", list("set_preset_setting" = "pressure", "index" = 1), ui)
	TEST_ASSERT_EQUAL(computer.selected_preset.pressure_threshold.min_2(), old_preset_threshold, "")

	var/gas_id = XGM.noteworthy_gases[1]
	var/was_scrubbed = (gas_id in computer.selected_preset.scrubbed_gases)
	computer.ui_act("set_preset_setting", list("set_preset_setting" = "scrubbed_gases", "gas" = gas_id), ui)
	TEST_ASSERT_EQUAL((gas_id in computer.selected_preset.scrubbed_gases), !was_scrubbed, "")

	var/old_target = computer.selected_preset.target_temperature
	computer.ui_act("set_preset_setting", list("set_preset_setting" = "target_temperature"), ui)
	TEST_ASSERT_EQUAL(computer.selected_preset.target_temperature, old_target, "")

	computer.ui_act("save_preset_setting", list(), ui)
	computer.ui_act("rename_preset", list(), ui)	// prompts: cancel, nothing renamed
	computer.ui_act("apply_preset_batch", list(), ui)	// prompts: cancel, nothing applied
	computer.ui_act("reset_preset", list(), ui)	// core preset: restores a fresh one
	TEST_ASSERT_EQUAL(computer.selected_preset.core, TRUE, "")

	computer.ui_act("set_mass_mode", list(), ui)

	var/obj/machinery/alarm/alarm = allocate(/obj/machinery/alarm)
	alarm.stat = 0
	alarm.config = new /datum/airalarm_configuration
	computer.ui_act("alarm", list("alarm" = "\ref[alarm]"), ui)
	TEST_ASSERT_EQUAL(computer.current, alarm, "")
	computer.ui_act("screen", list("screen" = 2), ui)
	TEST_ASSERT_EQUAL(alarm.screen, 2, "")
	alarm.alarmActivated = FALSE
	computer.ui_act("atmos_alarm", list(), ui)
	TEST_ASSERT_EQUAL(alarm.alarmActivated, TRUE, "")
	computer.ui_act("atmos_reset", list(), ui)
	TEST_ASSERT_EQUAL(alarm.alarmActivated, FALSE, "")
	alarm.rcon_setting = RCON_NO
	alarm.alarmActivated = FALSE
	computer.ui_act("atmos_alarm", list(), ui)
	TEST_ASSERT_EQUAL(alarm.alarmActivated, FALSE, "")
	alarm.rcon_setting = RCON_YES

	computer.ui_act("reset", list(), ui)
	TEST_ASSERT_EQUAL(computer.current, null, "")

	computer.ui_act("logout", list(), ui)
	TEST_ASSERT_EQUAL(computer.log_in_id, null, "")
	computer.log_in_id = id
	computer.emagged = TRUE
	computer.ui_act("logout", list(), ui)
	TEST_ASSERT_EQUAL(computer.log_in_id, id, "")

	computer.emagged = FALSE
	computer.log_in_id = null
	user.drop_item(id)
	computer.selected_preset = null
	computer.ui_act("select_preset", list("select_preset" = "Human"), ui)
	TEST_ASSERT_EQUAL(computer.selected_preset, null, "")

	airalarm_presets = saved_presets

	usr = null


/datum/unit_test/parity_a/advanced_airlock/start()
	var/obj/machinery/embedded_controller/radio/advanced_airlock_controller/console = allocate(/obj/machinery/embedded_controller/radio/advanced_airlock_controller)
	console.initialize()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/datum/tgui/ui = parity_ui(user, console, "AirlockConsole")
	usr = user
	console.stat = 0

	console.ui_act("command", list("command" = "cycle_ext"), ui)
	TEST_ASSERT_EQUAL(console.program.state, 0, "")	// STATE_WAIT
	TEST_ASSERT_EQUAL(console.program.target_state, -2, "")	// TARGET_OUTOPEN
	console.ui_act("command", list("command" = "cycle_int"), ui)
	TEST_ASSERT_EQUAL(console.program.target_state, -1, "")	// TARGET_INOPEN
	console.ui_act("command", list("command" = "purge"), ui)
	TEST_ASSERT_EQUAL(console.program.memory["purge"], 1, "")
	console.ui_act("command", list("command" = "purge"), ui)
	TEST_ASSERT_EQUAL(console.program.memory["purge"], 0, "")
	console.ui_act("command", list("command" = "secure"), ui)
	TEST_ASSERT_EQUAL(console.program.memory["secure"], 1, "")
	console.ui_act("command", list("command" = "secure"), ui)
	TEST_ASSERT_EQUAL(console.program.memory["secure"], 0, "")
	console.ui_act("command", list("command" = "abort"), ui)
	TEST_ASSERT_EQUAL(console.program.target_state, 0, "")	// TARGET_NONE
	TEST_ASSERT_EQUAL(console.program.memory["target_pressure"], ONE_ATMOSPHERE, "")
	console.ui_act("command", list("command" = "force_ext"), ui)
	console.ui_act("command", list("command" = "force_int"), ui)

	TEST_ASSERT_EQUAL(console.ui_act("command", list("command" = "bogus"), ui), FALSE, "")

	usr = null

/datum/unit_test/parity_a/simple_airlock/start()
	var/obj/machinery/embedded_controller/radio/airlock_controller/console = allocate(/obj/machinery/embedded_controller/radio/airlock_controller)
	console.initialize()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/datum/tgui/ui = parity_ui(user, console, "AirlockConsole")
	usr = user
	console.stat = 0

	console.ui_act("command", list("command" = "cycle_ext"), ui)
	TEST_ASSERT_EQUAL(console.program.target_state, -2, "")
	console.ui_act("command", list("command" = "cycle_int"), ui)
	TEST_ASSERT_EQUAL(console.program.target_state, -1, "")
	var/secure_before = console.program.memory["secure"]
	console.ui_act("command", list("command" = "secure"), ui)
	TEST_ASSERT_EQUAL(console.program.memory["secure"], !secure_before, "")
	console.ui_act("command", list("command" = "abort"), ui)
	TEST_ASSERT_EQUAL(console.program.target_state, 0, "")
	TEST_ASSERT_EQUAL(console.program.memory["target_pressure"], ONE_ATMOSPHERE, "")
	console.ui_act("command", list("command" = "force_ext"), ui)
	console.ui_act("command", list("command" = "force_int"), ui)

	console.program.memory["purge"] = 0
	TEST_ASSERT_EQUAL(console.ui_act("command", list("command" = "purge"), ui), FALSE, "")
	TEST_ASSERT_EQUAL(console.program.memory["purge"], 0, "")

	TEST_ASSERT_EQUAL(console.ui_data(user)["secure"], console.program.memory["secure"], "")

	usr = null

/datum/unit_test/parity_a/door_access/start()
	var/obj/machinery/embedded_controller/radio/access_controller/console = allocate(/obj/machinery/embedded_controller/radio/access_controller)
	console.initialize()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/datum/tgui/ui = parity_ui(user, console, "AirlockConsole")
	usr = user
	console.stat = 0

	// both doors start closed, so locking either is allowed
	console.program.memory["exterior_status"]["state"] = "open"
	console.ui_act("command", list("command" = "force_ext"), ui)
	console.program.memory["interior_status"]["state"] = "open"
	console.ui_act("command", list("command" = "force_int"), ui)

	console.program.memory["interior_status"]["state"] = "open"
	console.program.memory["exterior_status"]["state"] = "closed"
	TEST_ASSERT_EQUAL(console.ui_act("command", list("command" = "force_ext"), ui), FALSE, "")
	console.program.memory["interior_status"]["state"] = "closed"
	console.program.memory["exterior_status"]["state"] = "open"
	TEST_ASSERT_EQUAL(console.ui_act("command", list("command" = "force_int"), ui), FALSE, "")

	TEST_ASSERT_EQUAL(console.ui_act("command", list("command" = "cycle_ext_door"), ui), TRUE, "")
	TEST_ASSERT_EQUAL(console.ui_act("command", list("command" = "cycle_int_door"), ui), TRUE, "")

	TEST_ASSERT_EQUAL(console.ui_act("command", list("command" = "abort"), ui), FALSE, "")

	usr = null

/datum/unit_test/parity_a/pressure_regulator/start()
	var/obj/machinery/embedded_controller/radio/pressure_regulator/console = allocate(/obj/machinery/embedded_controller/radio/pressure_regulator)
	console.initialize()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/datum/tgui/ui = parity_ui(user, console, "AirlockConsole")
	usr = user
	console.stat = 0

	console.ui_act("command", list("command" = "cycle_ext"), ui)
	TEST_ASSERT_EQUAL(console.program.target_state, -2, "")
	console.ui_act("command", list("command" = "cycle_int"), ui)
	TEST_ASSERT_EQUAL(console.program.target_state, -1, "")
	console.ui_act("command", list("command" = "abort"), ui)
	// abort aims the program at ambient pressure; process() picks the next state itself
	TEST_ASSERT_EQUAL(console.program.target_state, 0, "")	// TARGET_NONE
	TEST_ASSERT_EQUAL(console.program.memory["target_pressure"], ONE_ATMOSPHERE, "")

	TEST_ASSERT_EQUAL(console.ui_act("command", list("command" = "force_ext"), ui), FALSE, "")
	TEST_ASSERT_EQUAL(console.ui_act("command", list("command" = "secure"), ui), FALSE, "")

	usr = null

// The device commands the air alarm window sends over the radio. The alarm only forwards them, so a
// spy records the signal data it would have posted.
/obj/machinery/alarm/unit_test_spy
	var/sent_target
	var/list/sent_command

/obj/machinery/alarm/unit_test_spy/send_signal(var/target, var/list/command)
	sent_target = target
	sent_command = command.Copy()
	return 1

/datum/unit_test/parity_a/air_alarm_device_commands/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/alarm/unit_test_spy/alarm = allocate(/obj/machinery/alarm/unit_test_spy)
	var/datum/tgui/ui = parity_ui(user, alarm, "AirAlarm")
	usr = user
	alarm.stat = 0
	alarm.buildstage = 2
	alarm.shorted = 0
	alarm.locked = FALSE
	alarm.config = new /datum/airalarm_configuration

	// A vent or scrubber toggle names the setting by the command, with its value.
	TEST_ASSERT_EQUAL(alarm.ui_act("command", list("id_tag" = "vent1", "command" = "power", "val" = "1"), ui), TRUE, "air alarm vent power: handled")
	TEST_ASSERT_EQUAL(alarm.sent_target, "vent1", "air alarm vent power: sent to the vent")
	TEST_ASSERT_EQUAL(alarm.sent_command["power"], 1, "air alarm vent power: the power key carries the value")
	TEST_ASSERT_EQUAL(alarm.sent_command["command"], null, "air alarm vent power: no key named after the parameter")

	TEST_ASSERT_EQUAL(alarm.ui_act("command", list("id_tag" = "scrub1", "command" = "scrubbing", "val" = "0"), ui), TRUE, "air alarm scrubber mode: handled")
	TEST_ASSERT_EQUAL(alarm.sent_target, "scrub1", "air alarm scrubber mode: sent to the scrubber")
	TEST_ASSERT_EQUAL(alarm.sent_command["scrubbing"], 0, "air alarm scrubber mode: the scrubbing key carries the value")

	TEST_ASSERT_EQUAL(alarm.ui_act("command", list("id_tag" = "scrub1", "command" = GAS_OXYGEN, "val" = "1"), ui), TRUE, "air alarm gas filter: handled")
	TEST_ASSERT_EQUAL(alarm.sent_command["[GAS_OXYGEN]_scrub"], 1, "air alarm gas filter: the gas filter key carries the value")
/datum/unit_test/parity_a/atmos_control_device_commands/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/computer/atmoscontrol/computer = allocate(/obj/machinery/computer/atmoscontrol)
	var/datum/tgui/ui = parity_ui(user, computer, "AtmosControl")
	usr = user
	computer.stat = 0
	var/obj/item/weapon/card/id/id = allocate(/obj/item/weapon/card/id)
	id.access = list(access_ce, access_atmospherics)
	user.put_in_hands(id)
	computer.ui_act("login", list(), ui)

	var/obj/machinery/alarm/unit_test_spy/alarm = allocate(/obj/machinery/alarm/unit_test_spy)
	alarm.stat = 0
	alarm.config = new /datum/airalarm_configuration
	alarm.rcon_setting = RCON_YES
	computer.ui_act("alarm", list("alarm" = "\ref[alarm]"), ui)
	TEST_ASSERT_EQUAL(computer.current, alarm, "The console did not select the alarm.")

	TEST_ASSERT_EQUAL(computer.ui_act("command", list("id_tag" = "vent1", "command" = "power", "val" = "1"), ui), TRUE, "atmos control vent power: handled")
	TEST_ASSERT_EQUAL(alarm.sent_target, "vent1", "atmos control vent power: sent to the vent")
	TEST_ASSERT_EQUAL(alarm.sent_command["power"], 1, "atmos control vent power: the power key carries the value")
	TEST_ASSERT_EQUAL(alarm.sent_command["command"], null, "atmos control vent power: no key named after the parameter")
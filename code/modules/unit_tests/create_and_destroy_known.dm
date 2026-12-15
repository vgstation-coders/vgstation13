// Burn-down backlog for the create_and_destroy test: types that leave something alive 30 seconds after
// they are made and qdel()'d, grouped by what held it on the runs that made this list.
// They are logged but don't fail the test. Fix a group, then delete the types the test reports as HARDDEL-FIXED.
/datum/unit_test/create_and_destroy/proc/get_known_hard_dels()
	var/list/paths = list(
		// Held by /datum/radio_frequency.devices[][]
		/obj/item/device/assembly/signaler,
		/obj/item/device/assembly/signaler/signaler_button,
		/obj/item/device/deskbell/signaler,
		/obj/item/device/deskbell/signaler/brig,
		/obj/item/device/deskbell/signaler/cargo,
		/obj/item/device/deskbell/signaler/hop,
		/obj/item/device/deskbell/signaler/medbay,
		/obj/item/device/deskbell/signaler/rnd,
		/obj/item/device/deskbell/signaler/trader,
		/obj/item/mulebot_laser,
		/obj/machinery/access_button,
		/obj/machinery/access_button/airlock_exterior,
		/obj/machinery/access_button/airlock_interior,
		/obj/machinery/air_sensor,
		/obj/machinery/airlock_sensor,
		/obj/machinery/airlock_sensor/airlock_exterior,
		/obj/machinery/airlock_sensor/airlock_interior,
		/obj/machinery/autoborger/conveyor,
		/obj/machinery/computer/general_air_control,
		/obj/machinery/computer/general_air_control/atmos_automation,
		/obj/machinery/computer/general_air_control/atmos_automation/burnchamber,
		/obj/machinery/computer/general_air_control/fuel_injection,
		/obj/machinery/computer/general_air_control/large_tank_control,
		/obj/machinery/computer/smelting,
		/obj/machinery/computer/smelting/recycling,
		/obj/machinery/computer/stacking_unit,
		/obj/machinery/computer/supermatter,
		/obj/machinery/conveyor_switch,
		/obj/machinery/conveyor_switch/oneway,
		/obj/machinery/conveyor_switch/oneway/reverse,
		/obj/machinery/door/airlock/alarmlock,
		/obj/machinery/magnetic_controller,
		/obj/machinery/magnetic_module,
		/obj/machinery/mineral/processing_unit,
		/obj/machinery/mineral/processing_unit/recycle,
		/obj/machinery/mineral/stacking_machine,
		/obj/machinery/navbeacon,
		/obj/machinery/status_display,
		/obj/machinery/status_display/supply,
		/obj/structure/closet/crate/secure/loot/vg_trash,
		/obj/structure/closet/secure_closet/animal,
		/obj/structure/closet/secure_closet/captains,
		/obj/structure/closet/secure_closet/hop,
		/obj/structure/closet/secure_closet/quartermaster,
		// No var holds what they leave: a spawn()/sleep() loop or callback still running with src.
		/obj/abstract/map/nest,
		/obj/abstract/map/nest/bear,
		/obj/abstract/map/nest/carp,
		/obj/abstract/map/nest/carp/limited,
		/obj/abstract/map/nest/deer,
		/obj/abstract/map/nest/lizard,
		/obj/abstract/map/nest/mouse,
		/obj/abstract/map/nest/mouse/limited,
		/obj/abstract/map/nest/necrozombie,
		/obj/abstract/map/nest/polarbear,
		/obj/abstract/map/nest/spider,
		/obj/abstract/map/nest/spider/limited,
		/obj/abstract/map/nest/wolf,
		/obj/effect/alien/egg,
		/obj/effect/alien/weeds/node,
		/obj/effect/cult_shortcut,
		/obj/effect/decal/cleanable/salt,
		/obj/effect/gateway/active,
		/obj/effect/gateway/active/cult,
		/obj/effect/overlay/gravitywell,
		/obj/effect/space_dust,
		/obj/effect/space_dust/strong,
		/obj/effect/space_dust/super,
		/obj/effect/space_dust/weak,
		/obj/item/allfruit/admin/pre_ticking,
		/obj/item/clothing/accessory/holomap_chip/destroyed,
		/obj/item/clothing/accessory/holster/knife/boot/preloaded,
		/obj/item/projectile/teslaball,
		/obj/item/projectile/teslaball/yellow,
		/obj/item/stack/sheet/snow,
		/obj/item/weapon/carnivorous_pumpkin,
		/obj/item/weapon/grenade/flashbang/clusterbang/segment,
		/obj/item/weapon/reagent_containers/food/snacks/borer_egg/defected,
		/obj/machinery/vending/sale/trader/probe,
		// Held by /datum/sound_emitter.source
		/obj/machinery/alarm,
		/obj/machinery/alarm/execution,
		/obj/machinery/alarm/isolation,
		/obj/machinery/alarm/server,
		/obj/machinery/alarm/vacuum,
		/obj/machinery/alarm/vox,
		/obj/machinery/alarm/xenobio,
		/obj/machinery/portable_atmospherics/canister,
		/obj/machinery/portable_atmospherics/canister/air,
		/obj/machinery/portable_atmospherics/canister/carbon_dioxide,
		/obj/machinery/portable_atmospherics/canister/cryotheum,
		/obj/machinery/portable_atmospherics/canister/nitrogen,
		/obj/machinery/portable_atmospherics/canister/old,
		/obj/machinery/portable_atmospherics/canister/old/oxygen,
		/obj/machinery/portable_atmospherics/canister/old/plasma,
		/obj/machinery/portable_atmospherics/canister/oxygen,
		/obj/machinery/portable_atmospherics/canister/plasma,
		/obj/machinery/portable_atmospherics/canister/plasma/broken,
		/obj/machinery/portable_atmospherics/canister/radon,
		/obj/machinery/portable_atmospherics/canister/sleeping_agent,
		/obj/machinery/power/battery/smes,
		/obj/machinery/power/battery/smes/pristine,
		/obj/machinery/power/battery/smes/vault_listening,
		// Held by /obj/machinery/portable_atmospherics/canister/air.sound_emitter
		/obj/effect/landmark/spacepod/guaranteed,
		/obj/effect/spawner/window,
		/obj/mecha,
		/obj/mecha/combat,
		/obj/mecha/combat/honker,
		/obj/mecha/combat/roswell,
		/obj/mecha/medical,
		/obj/mecha/medical/odysseus,
		/obj/mecha/medical/odysseus/unit_test_message_sink,
		/obj/mecha/working,
		/obj/mecha/working/clarke,
		/obj/mecha/working/hoverpod,
		/obj/mecha/working/ripley/mk2,
		/obj/mecha/working/ripley/mk2/firefighter,
		/obj/mecha/working/ripley/mk2/firefighter/deathripley,
		/obj/spacepod,
		/obj/spacepod/civilian,
		/obj/spacepod/random,
		/obj/spacepod/taxi,
		// Held by /datum/effect/system/trail.holder
		/mob/living/silicon/robot/syndie/blitz,
		/mob/living/simple_animal/hostile/humanoid/nazi/spacetrooper,
		/mob/living/simple_animal/hostile/mechahitler,
		/mob/living/simple_animal/hostile/retaliate/malf_drone,
		/mob/living/simple_animal/hostile/retaliate/malf_drone/vault,
		/obj/effect/landmark/corpse/syndicatecommando,
		/obj/effect/landmark/corpse/syndicateexec/space,
		/obj/item/weapon/tank/jetpack,
		/obj/item/weapon/tank/jetpack/carbondioxide,
		/obj/item/weapon/tank/jetpack/carbondioxide/silicon,
		/obj/item/weapon/tank/jetpack/nitrogen,
		/obj/item/weapon/tank/jetpack/oxygen,
		/obj/item/weapon/tank/jetpack/oxygen/nukeops,
		/obj/item/weapon/tank/jetpack/void,
		/obj/structure/closet/malf/suits,
		/obj/structure/closet/syndicate/personal,
		/obj/structure/closet/vox_raiders,
		/obj/structure/closet/vox_raiders/trader,
		// Left in camera_names[]
		/mob/living/silicon/robot,
		/mob/living/silicon/robot/debug_droideka,
		/mob/living/silicon/robot/mommi/nt,
		/mob/living/silicon/robot/starman,
		/mob/living/silicon/robot/syndie/crisis,
		/mob/living/simple_animal/spiderbot,
		/obj/machinery/camera,
		/obj/machinery/camera/autoname,
		/obj/machinery/camera/emp_proof,
		/obj/machinery/camera/flawless,
		/obj/machinery/camera/motion,
		/obj/machinery/camera/noview,
		/obj/machinery/camera/xray,
		// Held by /datum/power_connection/consumer/cable.parent
		/mob/living/simple_animal/hostile/syphoner,
		/obj/item/device/powersink,
		/obj/machinery/shield_capacitor,
		/obj/machinery/shieldwallgen,
		/obj/machinery/shieldwallgen/free_access,
		/obj/machinery/shieldwallgen/holofield,
		/obj/machinery/singularity_beacon,
		/obj/machinery/singularity_beacon/syndicate,
		// Left in map_pickspawners[][]
		/obj/abstract/map/spawner/pick_spawner/mecha_wreckage,
		/obj/abstract/map/spawner/pick_spawner/mecha_wreckage_equip,
		/obj/abstract/map/spawner/pick_spawner/mecha_wreckage_good,
		/obj/abstract/map/spawner/pick_spawner/yellowgloves,
		/obj/abstract/map/spawner/pick_spawner/yellowgloves/cyborgcharger,
		/obj/abstract/map/spawner/pick_spawner/yellowgloves/tcomms_storage,
		/obj/abstract/map/spawner/pick_spawner/yellowgloves/technicalstorage,
		// Left in micd_cameras[]
		/obj/item/clothing/accessory/spesstv_tactical_camera,
		/obj/item/weapon/storage/lockbox/team_security_cameras,
		/obj/machinery/camera/all,
		/obj/machinery/camera/arena,
		/obj/machinery/camera/arena/spesstv,
		/obj/machinery/camera/hearing,
		// Held by /atom/movable/border_dummy.locked_to
		/obj/structure/stairs,
		/obj/structure/stairs/east,
		/obj/structure/stairs/north,
		/obj/structure/stairs/south,
		/obj/structure/stairs/west,
		// Held by /datum/action/vehicle/toggle_headlights.target
		/obj/structure/bed/chair/vehicle/mower,
		/obj/structure/bed/chair/vehicle/snowmobile,
		/obj/structure/bed/chair/vehicle/snowmobile/syndicate,
		/obj/structure/bed/chair/vehicle/snowmobile/universal,
		/obj/structure/bed/chair/vehicle/tractor,
		// Left in media_receivers[][]
		/mob/living/carbon/complex/gondola/radio,
		/obj/machinery/media/receiver,
		/obj/machinery/media/receiver/boombox,
		/obj/machinery/media/receiver/boombox/wallmount/muzak,
		/obj/machinery/media/receiver/boombox/wallmount/shuttle,
		// Held by /datum/construction/flatpack_unpack.holder
		/obj/structure/closet/crate/flatpack/ancient,
		/obj/structure/closet/crate/flatpack/ancient/chemmaster_electrolyzer,
		/obj/structure/closet/crate/flatpack/ancient/condiment_dispenser,
		/obj/structure/closet/crate/flatpack/ancient/prisoner_autoclother,
		// Held by /datum/effect/system/smoke_spread.holder
		/obj/effect/spawner/mecha/mauler,
		/obj/mecha/combat/marauder,
		/obj/mecha/combat/marauder/mauler,
		/obj/mecha/combat/marauder/series,
		// Held by /obj/item/device/transfer_valve/mediumsize.attached_device
		/obj/effect/spawner/newbomb,
		/obj/effect/spawner/newbomb/proximity,
		/obj/effect/spawner/newbomb/radio,
		/obj/effect/spawner/newbomb/timer,
		// Left in machines[]
		/obj/machinery/computer/pod,
		/obj/machinery/computer/pod/old,
		/obj/machinery/computer/pod/old/swf,
		/obj/machinery/computer/pod/old/syndicate,
		// Left in media_transmitters[][]
		/obj/machinery/media/transmitter,
		/obj/machinery/media/transmitter/broadcast,
		/obj/machinery/media/transmitter/broadcast/dj,
		/obj/machinery/media/transmitter/broadcast/shuttle,
		// Left in pitbulls_exclude_kinlist[]
		/mob/living/simple_animal/hostile/pitbull,
		/mob/living/simple_animal/hostile/pitbull/summoned_pitbull,
		/mob/living/simple_animal/hostile/pitbull/summoned_pitbull/smashednslammed,
		/obj/item/weapon/storage/belt/lazarus/antag,
		// Left in power_machines[]
		/obj/abstract/map/spawner/engi/machinery,
		/obj/abstract/map/spawner/highrisk,
		/obj/structure/closet/crate/flatpack/starscreen_capacitor,
		/obj/structure/closet/crate/secure/large/meteor_shieldwallgen,
		// Held by /area/vault/supermarket/shop.items[]
		/obj/abstract/map/spawner/supermarket/circuits,
		/obj/abstract/map/spawner/supermarket/clothing,
		/obj/abstract/map/spawner/supermarket/tools,
		// Held by /datum/action/vehicle/toggle_headlights/siren.target
		/obj/structure/bed/chair/vehicle/secway/custom/everything,
		/obj/structure/bed/chair/vehicle/snowmobile/security,
		/obj/structure/bed/chair/vehicle/tractor/fire,
		// Held by /datum/context_click/digi_die.holder
		/obj/item/weapon/dice/borg,
		/obj/item/weapon/robot_module/butler,
		/obj/item/weapon/storage/pill_bottle/dice/with_die,
		// Held by /datum/map_persistence_type/trash.tracking[]
		/obj/abstract/loot_spawner/trash,
		/obj/abstract/loot_spawner/trash/on_ground,
		/obj/item/trash/soda_cans,
		// Held by /datum/rcd_grouped_schematic/destroy_all.linked_rcd
		/obj/item/device/rcd/matter/engineering/mech,
		/obj/item/device/rcd/matter/engineering/pre_loaded/adv/admin,
		/obj/item/device/rcd/matter/engineering/rust_vault,
		// Held by /datum/subsystem/plant.processing_plants[]
		/obj/effect/plantsegment,
		/obj/effect/plantsegment/creeper,
		/obj/effect/plantsegment/single,
		// Held by /obj/item/weapon/card/id.loc
		/obj/machinery/bot/ed209,
		/obj/machinery/bot/ed209/bluetag,
		/obj/machinery/bot/ed209/redtag,
		// Held by /obj/item/weapon/spacecash/c1000.loc
		/obj/effect/landmark/corpse/trader,
		/obj/effect/landmark/corpse/trader/medic,
		/obj/item/weapon/storage/wallet/random,
		// Left in thermal_entropy_containers[]
		/mob/living/simple_animal/hostile/humanoid/janitor,
		/obj/effect/landmark/corpse/diona/junkie,
		/obj/effect/landmark/corpse/janitor/chempack,
		// Held by /datum/action/pd_change_camera.target
		/mob/living/simple_animal/hostile/pulse_demon,
		/mob/living/simple_animal/hostile/pulse_demon/maxedout,
		// Held by /datum/context_click/pipe_planner.holder
		/obj/item/pipe_planner,
		/obj/structure/closet/secure_closet/engineering_atmos,
		// Held by /datum/daemon/teleport.my_atom
		/obj/item/weapon/katana/hesfast,
		/obj/item/weapon/melee/energy/sword/ninja,
		// Held by /datum/effect/system/trail/firebird.holder
		/obj/structure/bed/chair/vehicle/firebird,
		/obj/structure/bed/chair/vehicle/firebird/santa,
		// Held by /datum/global_iterator/mech_abductor.arg_list[]
		/obj/effect/decal/mecha_wreckage/roswell/graveyard,
		/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor,
		// Held by /datum/html_interface.ref
		/obj/machinery/atmospherics/unary/fissionfuelmaker,
		/obj/machinery/fissioncontroller,
		// Held by /datum/power_connection/consumer.parent
		/obj/item/device/flashlight/lamp,
		/obj/item/device/flashlight/lamp/green,
		// Held by /datum/recruiter.subject
		/mob/living/simple_animal/grue_egg,
		/obj/item/weapon/reagent_containers/food/snacks/borer_egg,
		// Held by /datum/research_tree/borer.borer
		/mob/living/simple_animal/borer,
		/mob/living/simple_animal/borer/defected_borer,
		// Held by /mob/living/simple_animal/hostile/wolf/alpha.pack_alpha (itself)
		/mob/living/simple_animal/hostile/wolf/alpha,
		/obj/abstract/map/spawner/mobs/wolf,
		// Held by /mob/living/simple_animal/space_worm.next
		/mob/living/simple_animal/cat,
		/mob/living/simple_animal/space_worm/head,
		// Held by /obj/abstract/particles_holder.main_holder
		/obj/abstract/mind_ui_element/bloodcult_eclipse_gauge,
		/obj/abstract/mind_ui_element/hoverable/shade_timer_gauge,
		// Held by /obj/item/device/radio/borg.virtualhearer
		/mob/living/silicon/pai,
		/mob/living/silicon/pai/wirejack_test,
		// Held by /obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp.chassis
		/obj/mecha/working/ripley/mining,
		/obj/mecha/working/ripley/preloaded,
		// Held by /obj/item/telephone.linked_landline
		/obj/landline,
		/obj/landline/red,
		// Held by /obj/item/weapon/coin/gold.loc
		/obj/effect/landmark/corpse/trader/pressure,
		/obj/structure/closet/secure_closet/personal/cabinet,
		// Held by /obj/item/weapon/gun/energy/laser/cannon.loc
		/obj/machinery/turret/centcomm,
		/obj/machinery/turret/centcomm/syndie,
		// Held by /spell/mech/durand/defence_mode.linked_mech
		/obj/mecha/combat/durand,
		/obj/mecha/combat/durand/old,
		// Held by /spell/mech/gygax/overload.linked_mech
		/obj/mecha/combat/gygax,
		/obj/mecha/combat/gygax/dark,
		// Left in requests_consoles_categorised[][]
		/obj/machinery/requests_console,
		/obj/machinery/requests_console/mechanic,
		// Destroyed but never moved off its turf.
		/mob/camera/aiEye,
		/obj/abstract/loot_spawner/bureaucracy,
		// Held by /callback.thing_to_call
		/obj/effect/decal/cleanable/golem_rune,
		// Held by /datum/automation/set_injector_power.parent
		/obj/machinery/computer/general_air_control/atmos_automation/air_mixing,
		// Held by /datum/construction/mannequin_frame.holder
		/obj/structure/mannequin_frame,
		// Held by /datum/construction/mecha_chassis/clarke.holder
		/obj/item/mecha_parts/chassis/clarke,
		// Held by /datum/construction/mecha_chassis/durand.holder
		/obj/item/mecha_parts/chassis/durand,
		// Held by /datum/construction/mecha_chassis/firefighter.holder
		/obj/item/mecha_parts/chassis/firefighter,
		// Held by /datum/construction/mecha_chassis/gygax.holder
		/obj/item/mecha_parts/chassis/gygax,
		// Held by /datum/construction/mecha_chassis/honker.holder
		/obj/item/mecha_parts/chassis/honker,
		// Held by /datum/construction/mecha_chassis/marauder.holder
		/obj/item/mecha_parts/chassis/marauder,
		// Held by /datum/construction/mecha_chassis/odysseus.holder
		/obj/item/mecha_parts/chassis/odysseus,
		// Held by /datum/construction/mecha_chassis/phazon.holder
		/obj/item/mecha_parts/chassis/phazon,
		// Held by /datum/construction/mecha_chassis/ripley.holder
		/obj/item/mecha_parts/chassis/ripley,
		// Held by /datum/construction/mecha_chassis/roswell.holder
		/obj/item/mecha_parts/chassis/roswell,
		// Held by /datum/construction/reversible/crank_charger.holder
		/obj/item/mounted/frame/apc_frame,
		// Held by /datum/construction/reversible/mass_driver.holder
		/obj/machinery/mass_driver_frame,
		// Held by /datum/construction/reversible/station_map.holder
		/obj/machinery/station_map_frame,
		// Held by /datum/construction/reversible/station_map/star_map.holder
		/obj/machinery/station_map_frame/star_map,
		// Held by /datum/context_click/cardhand.holder
		/obj/item/toy/cardhand,
		// Held by /datum/context_click/remote_control/four_button.holder
		/obj/item/device/remote/four_button,
		// Held by /datum/context_click/remote_control/three_button.holder
		/obj/item/device/remote/three_button,
		// Held by /datum/controller/occupations.labor_consoles[]
		/obj/machinery/computer/labor,
		// Held by /datum/global_iterator/mech_jail.arg_list[]
		/obj/item/mecha_parts/mecha_equipment/tool/jail,
		// Held by /datum/global_iterator/mech_sleeper.arg_list[]
		/obj/item/mecha_parts/mecha_equipment/tool/sleeper,
		// Held by /datum/global_iterator/mech_synth.arg_list[]
		/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun,
		// Held by /datum/power_connection.parent
		/obj/machinery/computer/powermonitor,
		// Held by /datum/rcd_grouped_schematic/airlock/external.linked_rcd
		/obj/item/device/rcd/matter/engineering/pre_loaded,
		// Held by /datum/rcd_grouped_schematic/airlock/mining.linked_rcd
		/obj/item/device/rcd/matter/engineering,
		// Held by /datum/rcd_scematic_grouping/build_wall/engi_std/CE.linked_rcd
		/obj/item/device/rcd/matter/engineering/pre_loaded/adv,
		// Held by /datum/reagents.my_atom
		/mob/living/simple_animal/hostile/retaliate/goat,
		// Held by /datum/selection_schematic/airlock_schematic.master
		/obj/item/mecha_parts/mecha_equipment/tool/red,
		// Held by /datum/selection_schematic/airlock_schematic/glass_command.master
		/obj/item/weapon/robot_module/engineering,
		// Held by /datum/selection_schematic/airlock_schematic/glass_med.master
		/obj/structure/closet/crate/rcd,
		// Held by /datum/selection_schematic/airlock_schematic/glass_sci.master
		/obj/item/weapon/robot_module/mommi/soviet,
		// Held by /datum/selection_schematic/airlock_schematic/med.master
		/mob/living/silicon/robot/mommi/soviet,
		// Held by /datum/shuttle/admin.control_consoles[]
		/obj/machinery/computer/shuttle_control/admin_shuttle,
		// Held by /datum/shuttle/bagel.control_consoles[]
		/obj/machinery/computer/shuttle_control/bagel,
		// Held by /datum/shuttle/brokeufo.control_consoles[]
		/obj/machinery/computer/shuttle_control/brokeufo,
		// Held by /datum/shuttle/deathsquad.control_consoles[]
		/obj/machinery/computer/shuttle_control/deathsquad,
		// Held by /datum/shuttle/elite_syndie.control_consoles[]
		/obj/machinery/computer/shuttle_control/elite_syndie,
		// Held by /datum/shuttle/ert.control_consoles[]
		/obj/machinery/computer/shuttle_control/ert,
		// Held by /datum/shuttle/exploration.control_consoles[]
		/obj/machinery/computer/shuttle_control/exploration,
		// Held by /datum/shuttle/lightship.control_consoles[]
		/obj/machinery/computer/shuttle_control/lightship,
		// Held by /datum/shuttle/mining.control_consoles[]
		/obj/machinery/computer/shuttle_control/mining,
		// Held by /datum/shuttle/research.control_consoles[]
		/obj/machinery/computer/shuttle_control/research,
		// Held by /datum/shuttle/salvage.control_consoles[]
		/obj/machinery/computer/shuttle_control/salvage,
		// Held by /datum/shuttle/security.control_consoles[]
		/obj/machinery/computer/shuttle_control/security,
		// Held by /datum/shuttle/striketeam.control_consoles[]
		/obj/machinery/computer/shuttle_control/striketeam,
		// Held by /datum/shuttle/syndicate.control_consoles[]
		/obj/machinery/computer/shuttle_control/syndicate,
		// Held by /datum/shuttle/trade.control_consoles[]
		/obj/machinery/computer/shuttle_control/trade,
		// Held by /datum/shuttle/transport.control_consoles[]
		/obj/machinery/computer/shuttle_control/transport,
		// Held by /datum/shuttle/vox.control_consoles[]
		/obj/machinery/computer/shuttle_control/vox,
		// Held by /mob/living/simple_animal/hostile/faithless.loc
		/obj/structure/cage/random_mob,
		// Held by /obj/effect/cryo_overlay.vis_locs[]
		/obj/machinery/atmospherics/unary/cryo_cell,
		// Held by /obj/effect/overlay/holoray.loc
		/obj/item/device/hologram_projector,
		// Held by /obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor.chassis
		/obj/mecha/combat/roswell/preloaded,
		// Held by /obj/item/mecha_parts/mecha_equipment/tool/sleeper.chassis
		/obj/mecha/medical/odysseus/murdysseus,
		// Held by /obj/item/weapon/coin/silver.loc
		/obj/item/weapon/storage/backpack/satchel/withwallet,
		// Held by /obj/item/weapon/grab.loc
		/mob/living/simple_animal/hostile/mimic/crate,
		// Held by /obj/item/weapon/gun/energy/gun.loc
		/obj/machinery/turret,
		// Held by /obj/item/weapon/gun/energy/heavydisintegrator.loc
		/obj/machinery/turret/mothership_lab/mkII,
		// Held by /obj/item/weapon/gun/energy/smalldisintegrator.loc
		/obj/machinery/turret/mothership_lab,
		// Held by /obj/item/weapon/gun/energy/taser.loc
		/obj/machinery/turret/portable,
		// Held by /obj/item/weapon/spacecash.loc
		/obj/effect/landmark/corpse/trader/stealth,
		// Held by /obj/item/weapon/spacecash/c10.loc
		/obj/effect/landmark/corpse/trader/carapace,
		// Held by /obj/landline/red.attached_to
		/obj/item/weapon/phone,
		// Held by /obj/landline/red.phone
		/obj/structure/closet/crate/meteor_panic,
		// Held by /obj/machinery/fissioncontroller.interface
		/obj/structure/closet/crate/flatpack/fission_controller,
		// Held by /obj/machinery/gateway/center.linked
		/obj/machinery/gateway,
		// Held by /obj/machinery/gateway/center/away.linked
		/obj/machinery/gateway/away,
		// Held by /obj/structure/closet/crate/flatpack/ancient/chemmaster_electrolyzer.machine
		/obj/structure/closet/crate/medical/yantar,
		// Held by /obj/structure/closet/crate/flatpack/ancient/condiment_dispenser.machine
		/obj/structure/closet/crate/freezer/zincsaucier,
		// Held by /obj/structure/closet/crate/flatpack/ancient/prisoner_autoclother.machine
		/obj/structure/closet/crate/chest/alcatraz,
		// Held by /obj/structure/reagent_dispensers/watertank.loc
		/obj/item/weapon/farmbot_arm_assembly,
		// Held by /spell/aoe_turf/time_suit/future_jump.suit
		/obj/item/clothing/suit/space/time,
		// Held by /spell/mech/marauder/thrusters.linked_mech
		/obj/mecha/combat/marauder/seraph,
		// Held by /spell/mech/phazon/phasing.linked_mech
		/obj/mecha/combat/phazon,
		// Left in account_DBs[]
		/obj/machinery/account_database,
		// Left in allfaxes[]
		/obj/machinery/faxmachine,
		// Left in dorfpod
		/obj/structure/dorfpod/center,
		// Left in nukedisk
		/obj/item/weapon/pinpointer/advpinpointer/time_agent,
		// Left in processing_objects[]
		/obj/effect/rust_em_field,
		// Left in rcd_list[]
		/obj/item/device/rcd/borg/engineering,
		// Left in sec_key_lockup
		/obj/structure/closet/secure_closet/sec_snowmobile_keys,
		// Only in some runs, mostly through random loot.
		/obj/abstract/map/spawner/maint/filled_crate,
		/obj/machinery/artifact, // Only with the electricity trigger: its power connection
		/obj/structure/closet/crate/secure/loot/vg_trader,
		/obj/structure/closet/crate/shoaljunk
	)
	var/list/known = list()
	for(var/path in paths)
		known[path] = TRUE
	return known

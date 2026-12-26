//Engineering related machinery boards.

//
//POWER STUFF
//

/datum/design/smes
	name = "Circuit Design (SMES)"
	desc = "Allows for the construction of circuit boards used to build Superconducting Magnetic Energy Storage Units."
	id="smes"
	req_tech = list(Tc_POWERSTORAGE = 4, Tc_ENGINEERING = 4, Tc_PROGRAMMING = 4)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/smes

/datum/design/portable_smes
	name = "Circuit Design (Portable SMES)"
	desc = "Allows for the construction of circuit boards used to build portable Superconducting Magnetic Energy Storage Units."
	id="portable_smes"
	req_tech = list(Tc_POWERSTORAGE = 5, Tc_ENGINEERING = 4, Tc_PROGRAMMING = 4)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/port_smes

/datum/design/portable_smes_port //Needed to connect the portable SMES.
	name = "Circuit Design (Portable SMES Port)"
	desc = "Allows for the construction of circuit boards used to build the connector to a portable SMES."
	id="portable_smes_port"
	req_tech = list(Tc_POWERSTORAGE = 5, Tc_ENGINEERING = 4, Tc_PROGRAMMING = 4)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/battery_port

/datum/design/treadmill
	name = "Circuit Design (Treadmill Generator)"
	desc = "Allows for the construction of circuit boards used to build Treadmill Generators."
	id="treadmill"
	req_tech = list(Tc_POWERSTORAGE = 4, Tc_ENGINEERING = 2)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/treadmill

/datum/design/cell_charger
	name = "Circuit Design (Cell Charger)"
	desc = "Allows for the construction of circuit boards used to build a Cell Charger."
	id = "cellcharger"
	req_tech = list(Tc_MATERIALS = 2, Tc_ENGINEERING = 2, Tc_POWERSTORAGE = 3)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 1000, SACID = 3)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/small/cell_charger

/datum/design/tracker_electronics
	name = "Circuit Design (Tracker Electronics)"
	desc = "Allows for the construction of circuit boards used to build a Solar Tracker."
	id = "trackerelectronics"
	req_tech = list(Tc_ENGINEERING = 2, Tc_POWERSTORAGE = 2)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/tracker_electronics

//
//P.A.C.M.A.N
//

/datum/design/pacman
	name = "PACMAN-type Generator Board"
	desc = "The circuit board that for a PACMAN-type portable generator."
	id = "pacman"
	req_tech = list(Tc_PROGRAMMING = 3, Tc_PLASMATECH = 3, Tc_POWERSTORAGE = 3, Tc_ENGINEERING = 3)
	build_type = IMPRINTER
	reliability_base = 79
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/pacman

/datum/design/superpacman
	name = "SUPERPACMAN-type Generator Board"
	desc = "The circuit board that for a SUPERPACMAN-type portable generator."
	id = "superpacman"
	req_tech = list(Tc_PROGRAMMING = 3, Tc_POWERSTORAGE = 4, Tc_ENGINEERING = 4)
	build_type = IMPRINTER
	reliability_base = 76
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/pacman/super

/datum/design/mrspacman
	name = "MRSPACMAN-type Generator Board"
	desc = "The circuit board that for a MRSPACMAN-type portable generator."
	id = "mrspacman"
	req_tech = list(Tc_PROGRAMMING = 3, Tc_POWERSTORAGE = 5, Tc_ENGINEERING = 5)
	build_type = IMPRINTER
	reliability_base = 74
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/pacman/mrs

/datum/design/babypacman
	name = "BABYPACMAN-type Generator Board"
	desc = "The circuit board that for a BABYPACMAN-type portable generator."
	id = "babypacman"
	req_tech = list(Tc_PROGRAMMING = 3, Tc_POWERSTORAGE = 6, Tc_ENGINEERING = 5)
	build_type = IMPRINTER
	reliability_base = 74
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/pacman/baby

/datum/design/professorpacman
	name = "PROFESSORPACMAN-type Generator Board"
	desc = "The circuit board that for a PROFESSORPACMAN-type portable generator."
	id = "professorpacman"
	req_tech = list(Tc_PROGRAMMING = 3, Tc_POWERSTORAGE = 7, Tc_ENGINEERING = 5)
	build_type = IMPRINTER
	reliability_base = 74
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/pacman/professor

//
//ATMOSPHERIC MACHINERY.
//

/datum/design/freezer
	name = "Circuit Design (Freezer)"
	desc = "Allows for the construction of circuit boards to build freezers."
	id = "freezer"
	req_tech = list(Tc_POWERSTORAGE = 3, Tc_ENGINEERING = 4, Tc_BIOTECH = 4)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/freezer

/datum/design/heater
	name = "Circuit Design (Heater)"
	desc = "Allows for the construction of circuit boards to build heaters."
	id ="heater"
	req_tech = list(Tc_POWERSTORAGE = 3, Tc_ENGINEERING = 5, Tc_BIOTECH = 4)
	build_type = IMPRINTER
	materials = list (MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/heater

/datum/design/engine_injector
	name = "Circuit Design (Gas Injector)"
	desc = "Allows for the construction of circuit boards to build a ship's gas injectors."
	id = "engine_injector"
	req_tech = list(Tc_ENGINEERING = 3, Tc_PLASMATECH = 3)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/engine_injector

/datum/design/ion_bank
	name = "Circuit Design (Ion Capacitor Bank)"
	desc = "Allows for the construction of circuit boards to build a ship's ion capacitor banks."
	id = "ion_bank"
	req_tech = list(Tc_ENGINEERING = 3, Tc_POWERSTORAGE = 3)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/ion_bank

/datum/design/pipedispenser
	name = "Circuit Design (Pipe Dispenser)"
	desc = "Allows for the construction of circuit boards used to build a Pipe Dispenser."
	id = "pipedispenser"
	req_tech = list(Tc_PROGRAMMING = 3, Tc_MATERIALS = 3, Tc_ENGINEERING = 2, Tc_POWERSTORAGE = 2)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/pipedispenser

/datum/design/pipedispenser/disposal
	name = "Circuit Design (Disposal Pipe Dispenser)"
	desc = "Allows for the construction of circuit boards used to build a Pipe Dispenser."
	id = "dpipedispenser"
	req_tech = list(Tc_PROGRAMMING = 3, Tc_MATERIALS = 3, Tc_ENGINEERING = 2, Tc_POWERSTORAGE = 2)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/pipedispenser/disposal

/datum/design/airshield
	name = "Circuit Design (Airshield)"
	desc = "Allows for the construction of circuit boards to build airshields."
	id ="airshield"
	req_tech = list(Tc_MATERIALS = 3, Tc_ENGINEERING = 5, Tc_PROGRAMMING = 4)
	build_type = IMPRINTER
	materials = list (MAT_GLASS = 2000, SACID = 20)
	category = "Misc"
	build_path = /obj/item/weapon/circuitboard/airshield

/datum/design/firefoam_popper
	name = "Circuit Design (Firefoam Popper)"
	desc = "Allows for the construction of circuit boards used to build a firefoam popper."
	id = "fire_popper"
	req_tech = list(Tc_ENGINEERING = 2)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 1000, SACID = 20)
	category = "Misc"
	build_path = /obj/item/weapon/circuitboard/small/firefoam_popper

//
//MECHANICS MACHINES.
//

/datum/design/reverse_engine
	name = "Circuit Design (Reverse Engine)"
	desc = "Allows for the construction of circuit boards used to build a Reverse Engine."
	id = "reverse_engine"
	req_tech = list(Tc_MATERIALS = 6, Tc_PROGRAMMING = 4, Tc_ENGINEERING = 3, Tc_BLUESPACE = 3, Tc_POWERSTORAGE = 4)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/reverse_engine

/datum/design/blueprinter
	name = "Circuit Design (Blueprint Printer)"
	desc = "Allows for the construction of circuit boards used to build a Blueprint Printer."
	id = "blueprinter"
	req_tech = list(Tc_ENGINEERING = 3, Tc_PROGRAMMING = 3)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/blueprinter

/datum/design/general_fab
	name = "Circuit Design (General Fabricator)"
	desc = "Allows for the construction of circuit boards used to build a General Fabricator."
	id = "gen_fab"
	req_tech = list(Tc_MATERIALS = 3, Tc_ENGINEERING = 2, Tc_PROGRAMMING = 2)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/generalfab

/datum/design/flatpacker
	name = "Circuit Design (Flatpack Fabricator)"
	desc = "Allows for the construction of circuit boards used to build a Flatpack Fabricator."
	id = "flatpacker"
	req_tech = list(Tc_MATERIALS = 5, Tc_ENGINEERING = 4, Tc_POWERSTORAGE = 3, Tc_PROGRAMMING = 3)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/flatpacker

//BEAMS.

/datum/design/prism
	name = "Circuit Design (Optical Prism)"
	desc = "Allows for the construction of circuit boards used to build an optical prism."
	id = "prism"
	req_tech = list(Tc_PROGRAMMING = 3, Tc_ENGINEERING = 3)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/prism

//BEST ENGINE (DESIGN WISE)

/datum/design/rust_fuel_port
	name = "Internal circuitry (R-UST Mk. 7 fuel port)"
	desc = "Allows for the construction of circuit boards used to build a fuel injection port for the R-UST Mk. 7 fusion engine."
	id = "rust_fuel_port"
	req_tech = list(Tc_ENGINEERING = 4, Tc_MATERIALS = 5)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20, MAT_URANIUM = 3000)
	category = "Misc"
	build_path = /obj/item/weapon/module/rust_fuel_port

/datum/design/rust_fuel_compressor
	name = "Circuit Design (R-UST Mk. 7 fuel compressor)"
	desc = "Allows for the construction of circuit boards used to build a fuel compressor of the R-UST Mk. 7 fusion engine."
	id = "rust_fuel_compressor"
	req_tech = list(Tc_MATERIALS = 6, Tc_PLASMATECH = 4)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20, MAT_PLASMA = 3000, MAT_DIAMOND = 1000)
	category = "Misc"
	build_path = /obj/item/weapon/module/rust_fuel_compressor

/datum/design/rust_core
	name = "Internal circuitry (R-UST Mk. 7 tokamak core)"
	desc = "The circuit board that for a RUST-pattern tokamak fusion core."
	id = "rust_core"
	req_tech = list(Tc_BLUESPACE = 3, Tc_PLASMATECH = 4, Tc_MAGNETS = 5, Tc_POWERSTORAGE = 6)
	build_type = IMPRINTER
	reliability_base = 79
	materials = list(MAT_GLASS = 2000, SACID = 20, MAT_PLASMA = 3000, MAT_DIAMOND = 2000)
	category = "Misc"
	build_path = /obj/item/weapon/circuitboard/rust_core

/datum/design/rust_injector
	name = "Internal circuitry (R-UST Mk. 7 fuel injector)"
	desc = "The circuit board that for a RUST-pattern particle accelerator."
	id = "rust_fuel_injector"
	req_tech = list(Tc_POWERSTORAGE = 3, Tc_ENGINEERING = 4, Tc_PLASMATECH = 4, Tc_MATERIALS = 6)
	build_type = IMPRINTER
	reliability_base = 79
	materials = list(MAT_GLASS = 2000, SACID = 20, MAT_PLASMA = 3000, MAT_URANIUM = 2000)
	category = "Misc"
	build_path = /obj/item/weapon/circuitboard/rust_injector

//Cael shield gen designs.

/datum/design/shield_gen_ex
	name = "Circuit Design (Starscreen-EX External shield generator)"
	desc = "Allows for the construction of circuit boards used to build a Starscreen-EX external shield generator."
	id = "shield_gen"
	req_tech = list(Tc_BLUESPACE = 4, Tc_PLASMATECH = 3)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20, MAT_DIAMOND = 2000, MAT_GOLD = 2000)
	build_path = /obj/item/weapon/circuitboard/shield_gen_ex

/datum/design/shield_gen
	name = "Circuit Design (Starscreen shield generator)"
	desc = "Allows for the construction of circuit boards used to build a Starscreen shield generator."
	id = "shield_gen"
	req_tech = list(Tc_BLUESPACE = 4, Tc_PLASMATECH = 3)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20, MAT_DIAMOND = 2000, MAT_GOLD = 2000)
	build_path = /obj/machinery/shield_gen

/datum/design/shield_cap
	name = "Circuit Design (Starscreen shield capacitor)"
	desc = "Allows for the construction of circuit boards used to build a Starscreen shield capacitor."
	id = "shield_cap"
	req_tech = list(Tc_MAGNETS = 3, Tc_POWERSTORAGE = 4)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20, MAT_GOLD = 2000)
	build_path = /obj/item/weapon/circuitboard/shield_cap

// fission (machine) boards.




/datum/design/fission_control_rod
	name = "Internal circuitry (Control rod)"
	desc = "Allows for the construction of circuit boards used to build control rods for a fission reactor."
	id = "fission_control_rod"
	req_tech = list(Tc_ENGINEERING = 4, Tc_MATERIALS = 4)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Misc"
	build_path = /obj/item/weapon/circuitboard/fission_control_rod

/datum/design/fission_fuel_rod
	name = "Internal circuitry (Fuel rod)"
	desc = "Allows for the construction of circuit boards used to build fuel rods for a fission reactor."
	id = "fission_fuel_rod"
	req_tech = list(Tc_ENGINEERING = 4, Tc_MATERIALS = 4)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Misc"
	build_path = /obj/item/weapon/circuitboard/fission_fuel_rod


/datum/design/gas_extractor
	name = "Circuit Design (Gas Extractor)"
	desc = "Allows for the construction of circuit boards used to build a surface gas extractor."
	id = "gas_extractor"
	req_tech = list(Tc_PROGRAMMING = 2, Tc_EXPLORATION = 1)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/gas_extractor

/datum/design/holofield_generator
	name = "Circuit Design (Holofield Generator)"
	desc = "Allows for the construction of circuit boards used to build a Holofield Generator."
	id = "holofield_generator"
	req_tech = list(Tc_MAGNETS = 2, Tc_BLUESPACE = 3, Tc_EXPLORATION = 1)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/holofield

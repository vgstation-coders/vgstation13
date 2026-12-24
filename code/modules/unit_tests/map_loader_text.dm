// Text in a map loaded while the game runs comes out as it does in a compiled map.
/datum/unit_test/map_loader_text
	var/const/MAP_PATH = "data/unit_test_map_loader_text.dmm"

/datum/unit_test/map_loader_text/Destroy()
	fdel(MAP_PATH)
	return ..()

/datum/unit_test/map_loader_text/start()
	// ' stands for " here. The first tile is on one line, and the second is as map editors save it
	var/map_text = @{"'a' = (/obj/item{name = '\improper Test Item (1)'; desc = 'It says \'no; (not) yet\''},/turf/simulated/floor,/area/vault{name = '\improper Test Area (2)'})
'b' = (
/obj/item{
	name = '\proper test \[item\]';
	desc = ''
	},
/turf/simulated/floor,
/area/vault)

(1,1,1) = {'
ab
'}"}
	fdel(MAP_PATH)
	file(MAP_PATH) << replacetext(map_text, "'", "\"")

	var/datum/map_element/ME = new
	ME.file_path = MAP_PATH
	ME.own_areas = TRUE // So that the name isn't given to an area of the map
	ME.load(run_loc_bottom_left.x - 1, run_loc_bottom_left.y - 1, run_loc_bottom_left.z)
	map_elements -= ME

	var/obj/item/first = locate() in get_test_turf(0, 0)
	TEST_ASSERT(first, "The first tile's item wasn't loaded")
	TEST_ASSERT_EQUAL(first.name, "\improper Test Item (1)", "An improper name differs from a compiled one")
	TEST_ASSERT_EQUAL("\the [first], \a [first]", "the Test Item (1), a Test Item (1)", "An improper name has the wrong articles")
	TEST_ASSERT_EQUAL(first.desc, "It says \"no; (not) yet\"", "Quotes in a string were misread")

	var/area/A = get_area(first)
	TEST_ASSERT_EQUAL(A.name, "\improper Test Area (2)", "An area's improper name differs from a compiled one")
	TEST_ASSERT_EQUAL("\the [A]", "the Test Area (2)", "An area's improper name has the wrong article")

	var/obj/item/second = locate() in get_test_turf(1, 0)
	TEST_ASSERT(second, "The second tile's item wasn't loaded")
	TEST_ASSERT_EQUAL(second.name, "\proper test \[item\]", "A proper name differs from a compiled one")
	TEST_ASSERT_EQUAL("\the [second]", "test \[item\]", "A proper name has an article")
	TEST_ASSERT_EQUAL(second.desc, "", "An empty string isn't empty")

	var/list/values = readlist(@{"names = list("\improper x (y)", "a \"b\""); amounts = list("c" = 10, "d" = 5000); escapes = "\\ \n \red""}, ";")
	var/list/names = values["names"]
	TEST_ASSERT_EQUAL(names.len, 2, "A list has the wrong length")
	TEST_ASSERT_EQUAL(names[1], "\improper x (y)", "An improper name in a list differs from a compiled one")
	TEST_ASSERT_EQUAL(names[2], "a \"b\"", "Quotes in a list were misread")
	TEST_ASSERT_EQUAL(values["amounts"]["d"], 5000, "The last number in a list was misread")
	TEST_ASSERT_EQUAL(values["escapes"], "\\ \n \\red", "The other escapes were misread")

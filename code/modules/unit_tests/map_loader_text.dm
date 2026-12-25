// Text in a map loaded while the game runs comes out as it does in a compiled map.
/datum/unit_test/map_loader_text
	var/const/MAP_PATH = "data/unit_test_map_loader_text.dmm"

/datum/unit_test/map_loader_text/Destroy()
	fdel(MAP_PATH)
	return ..()

// Loads a map from its text, with its bottom left tile on the given turf.
/datum/unit_test/map_loader_text/proc/load_map_text(var/map_text, var/turf/bottom_left)
	fdel(MAP_PATH)
	file(MAP_PATH) << map_text

	var/datum/map_element/ME = new
	ME.file_path = MAP_PATH
	ME.own_areas = TRUE // So that the name isn't given to an area of the map
	ME.load(bottom_left.x - 1, bottom_left.y - 1, bottom_left.z)
	map_elements -= ME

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
	load_map_text(replacetext(map_text, "'", "\""), get_test_turf(0, 0))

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

	// Any text comes back from a saved map, and so does what is saved after it
	var/saved_text = "\"C:\\new\", {a}; (b\n\n\tc \[d], caf\u00e9 \\improper \\"
	first.forceMove(get_test_turf(2, 0))
	for(var/obj/item/I in list(first, second))
		I.desc = saved_text
		I.pixel_x = 3
	var/dmm_suite/writer = new
	map_text = writer.write_map(get_test_turf(1, 0), get_test_turf(2, 0), DMM_IGNORE_AREAS)
	QDEL_NULL(first)
	QDEL_NULL(second)
	load_map_text(map_text, get_test_turf(1, 0))

	first = locate() in get_test_turf(2, 0)
	second = locate() in get_test_turf(1, 0)
	TEST_ASSERT(first && second, "The saved items weren't loaded")
	TEST_ASSERT_EQUAL(first.name, "\improper Test Item (1)", "An improper name changed when it was saved and loaded")
	TEST_ASSERT_EQUAL(second.name, "\proper test \[item\]", "A proper name changed when it was saved and loaded")
	for(var/obj/item/I in list(first, second))
		TEST_ASSERT_EQUAL(I.desc, saved_text, "Text changed when it was saved and loaded")
		TEST_ASSERT_EQUAL(I.pixel_x, 3, "A number after text changed when it was saved and loaded")

	var/list/values = readlist(@{"names = list("\improper x (y)", "a \"b\""); amounts = list("c" = 10, "d" = 5000); escapes = "\\ \n \t \red""}, ";")
	var/list/names = values["names"]
	TEST_ASSERT_EQUAL(names.len, 2, "A list has the wrong length")
	TEST_ASSERT_EQUAL(names[1], "\improper x (y)", "An improper name in a list differs from a compiled one")
	TEST_ASSERT_EQUAL(names[2], "a \"b\"", "Quotes in a list were misread")
	TEST_ASSERT_EQUAL(values["amounts"]["d"], 5000, "The last number in a list was misread")
	TEST_ASSERT_EQUAL(values["escapes"], "\\ \n \t \\red", "The other escapes were misread")

// Values in a map loaded while the game runs come out as they do in a compiled map.
/datum/unit_test/map_loader_values/start()
	var/list/compiled_values = list(
		"61" = 61,
		"/obj/item" = /obj/item,
		"null" = null,
		"list()" = list(),
		"list(61, -1.5, 61)" = list(61, -1.5, 61),
		"list(null, 1)" = list(null, 1),
		"list(/obj/item, /turf/space)" = list(/obj/item, /turf/space),
		"list(/obj/item = 2, /turf/space = null, \"a\" = /obj/item)" = list(/obj/item = 2, /turf/space = null, "a" = /obj/item),
		"list(\"a = b; c\", \"d) (e\", \"f = g\" = \"h, i\")" = list("a = b; c", "d) (e", "f = g" = "h, i"),
		"list(list(1, list(\"a\" = 2, \"b\")), list(), 3)" = list(list(1, list("a" = 2, "b")), list(), 3),
		"list(\"a\" = list(1, 2), \"b\" = list(\"c\" = list(/obj/item)))" = list("a" = list(1, 2), "b" = list("c" = list(/obj/item))))
	for(var/text in compiled_values)
		var/list/values = readlist("before = 1; value = [text]; after = 2", ";")
		TEST_ASSERT_EQUAL(values["before"], 1, "The number before [text] was misread")
		TEST_ASSERT_EQUAL(values["after"], 2, "The number after [text] was misread")
		TEST_ASSERT(same_value(values["value"], compiled_values[text]), "[text] differs from a compiled one: [json_encode(values["value"])]")

	// A bracket that never closes is just part of the text
	var/list/unclosed = readlist("a = foo (bar; b = list((1, (2, 3), 4); c = \"(;\"; d = (2; e = 3", ";")
	var/list/expected = list("a" = "foo (bar", "b" = list("(1", "(2, 3)", 4), "c" = "(;", "d" = "(2", "e" = 3)
	TEST_ASSERT(same_value(unclosed, expected), "Brackets that never close hid something: [json_encode(unclosed)]")

/datum/unit_test/map_loader_values/proc/same_value(var/value, var/other)
	if(!istype(value, /list) || !istype(other, /list))
		return value == other

	var/list/L = value
	var/list/O = other
	if(L.len != O.len)
		return FALSE
	for(var/i in 1 to L.len)
		if(!same_value(L[i], O[i]))
			return FALSE
		if((istext(L[i]) || ispath(L[i])) && !same_value(L[L[i]], O[O[i]]))
			return FALSE
	return TRUE

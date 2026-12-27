// Buying the Santa bundle dresses up the wizard and is sold once per round, but
// leaves the station alone: only the admin verb turns the universe to Christmas.

/datum/unit_test/santa_bundle
	var/bought_before

/datum/unit_test/santa_bundle/New()
	..()
	var/datum/spellbook_artifact/santa_bundle/bundle = new
	bought_before = bundle.bought
	bundle.bought = FALSE

/datum/unit_test/santa_bundle/Destroy()
	var/datum/spellbook_artifact/santa_bundle/bundle = new
	bundle.bought = bought_before
	..()

/datum/unit_test/santa_bundle/start()
	var/mob/living/carbon/human/wizard = allocate(/mob/living/carbon/human)
	var/datum/spellbook_artifact/santa_bundle/first_book = new
	var/datum/spellbook_artifact/santa_bundle/second_book = new
	var/datum/universal_state/universe_before = universe

	first_book.purchased(wizard)
	TEST_ASSERT(istype(wizard.wear_suit, /obj/item/clothing/suit/space/santa), "The bundle didn't dress the wizard as Santa.")
	TEST_ASSERT_EQUAL(universe, universe_before, "Buying the bundle changed the universe.")
	TEST_ASSERT_NULL(locate(/obj/structure/snow) in get_turf(wizard), "Buying the bundle covered the floor in snow.")
	TEST_ASSERT(second_book.bought, "Another wizard's spellbook doesn't know that the bundle was bought.")
	TEST_ASSERT(!second_book.can_buy(wizard), "Another wizard could still buy the bundle.")

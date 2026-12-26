/datum/unit_test/wiki_manuals/start()
	for(var/obj/item/weapon/book/book_type as anything in subtypesof(/obj/item/weapon/book))
		if(!initial(book_type.wiki_page))
			continue
		var/obj/item/weapon/book/book = allocate(book_type)
		var/url = book.get_wiki_url()
		TEST_ASSERT_EQUAL(findtext(url, "https://"), 1, "[book_type] is read at \"[url]\", which is not an https address.")
		TEST_ASSERT(!findtext(url, regex(@"[ +%]")), "[book_type] is read at \"[url]\". The chat's link to it only works without spaces or escaped characters.")

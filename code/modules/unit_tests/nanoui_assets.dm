// "Resend Resources" must resend what the client already has. The transport
// skips every file recorded in client.sent_assets, so the resend path has to
// forget this datum's files first. A unit test cannot create a /client, so the
// observable is the sent_assets record: after forget_sent() (the first step of
// send_all()) the NanoUI files must be gone from it and nothing else touched.

/// Stand-in for a client: the transport only needs its sent_assets list.
/datum/nanoui_assets_test_holder
	var/list/sent_assets = list()

/datum/unit_test/nanoui_assets_resend
	var/const/unrelated_asset = "unrelated_other_asset.png"
	var/const/unrelated_hash = "unrelated-hash"

/datum/unit_test/nanoui_assets_resend/start()
	var/datum/tg_asset/nanoui/nano_assets = get_tg_asset_datum(/datum/tg_asset/nanoui)
	TEST_ASSERT_NOTNULL(nano_assets, "the NanoUI asset datum is not available")

	var/list/all_assets = list()
	all_assets += nano_assets.common
	all_assets += nano_assets.templates
	all_assets += nano_assets.minimaps
	TEST_ASSERT(length(all_assets), "the NanoUI asset datum registered no assets, so the test would prove nothing")

	var/datum/nanoui_assets_test_holder/holder = allocate(/datum/nanoui_assets_test_holder)
	for (var/asset_name in all_assets)
		var/datum/asset_cache_item/ACI = all_assets[asset_name]
		holder.sent_assets[SSassets.transport.get_client_asset_name(asset_name, ACI)] = ACI.hash
	holder.sent_assets[unrelated_asset] = unrelated_hash

	nano_assets.forget_sent(holder)

	for (var/asset_name in all_assets)
		if (asset_name in holder.sent_assets)
			TEST_FAIL("forget_sent() left [asset_name] in sent_assets, so the transport would skip it.")
	if (holder.sent_assets[unrelated_asset] != unrelated_hash)
		TEST_FAIL("forget_sent() removed an asset that does not belong to NanoUI.")

	test_hashed_names(holder)

// Assets that do not keep their plain name are recorded as asset.<hash><ext>;
// forgetting them has to use that key, not the plain name.
/datum/unit_test/nanoui_assets_resend/proc/test_hashed_names(datum/nanoui_assets_test_holder/holder)
	var/datum/asset_cache_item/ACI = new /datum/asset_cache_item("hashed_probe.png", fcopy_rsc("nano/images/uiIcons16.png"))
	var/hashed_name = SSassets.transport.get_client_asset_name("hashed_probe.png", ACI)
	TEST_ASSERT(hashed_name != "hashed_probe.png" || SSassets.transport.dont_mutate_filenames, "a plain asset kept its plain name in the client record, so the hashed-name case is not exercised")

	holder.sent_assets[hashed_name] = ACI.hash
	SSassets.transport.forget_sent_assets(holder, list("hashed_probe.png" = ACI))
	TEST_ASSERT(!(hashed_name in holder.sent_assets), "forget_sent_assets() did not forget the hashed name [hashed_name]")

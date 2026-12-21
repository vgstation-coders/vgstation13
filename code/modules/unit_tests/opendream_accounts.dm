#ifdef OPENDREAM_KEY_HOOK_EXISTS

/// Each SS14 account gets a key no other player has, and codes from the BYOND link world move it to its BYOND key
/datum/unit_test/opendream_accounts/start()
	var/file = "data/unit_test_opendream_accounts.sqlite"
	var/players_file = "data/unit_test_opendream_players.sqlite"
	fdel(file)
	fdel(players_file)
	var/datum/opendream_accounts/accounts = new
	accounts.sqlite_file = file
	accounts.players_file = players_file
	accounts.sqlite_only = TRUE
	accounts.secret = "unit-test-secret-0123"
	// A BYOND player's characters
	accounts.query("CREATE TABLE client (ckey TEXT)", file = players_file)
	accounts.query("CREATE TABLE players (player_ckey TEXT)", file = players_file)
	accounts.query("INSERT INTO players (player_ckey) VALUES ('byondbob')", file = players_file)

	TEST_ASSERT_EQUAL(accounts.key_for("id-alice", "Alice"), "Alice", "A new account didn't get its SS14 name")
	TEST_ASSERT_EQUAL(accounts.key_for("id-alice", "Alicia"), "Alice", "An account lost its key when renamed")
	TEST_ASSERT_EQUAL(accounts.key_for("id-alice2", "alice"), "alice@ss14", "Two accounts got one ckey")
	TEST_ASSERT_EQUAL(accounts.key_for("id-alice3", "A_lice"), "A_lice@ss14.2", "Two accounts got one @ss14 ckey")
	TEST_ASSERT_EQUAL(accounts.key_for("id-bob", "ByondBob"), "ByondBob@ss14", "An account got a BYOND player's ckey")

	// Signed as tools/byond_link_world/byond_link_world.dm signs them
	TEST_ASSERT_EQUAL(accounts.code_signature("West3436", 14186473), "9903ee9473ed", "Link codes aren't signed like the BYOND link world's")
	var/now = round(world.realtime / 600)
	var/code = "[url_encode("Byond Bob")].[num2text(now + 15, 10)].[accounts.code_signature("Byond Bob", now + 15)]"
	TEST_ASSERT_EQUAL(accounts.link_account("id-bob", code), LINK_DONE, "A good code didn't link")
	TEST_ASSERT_EQUAL(accounts.key_for("id-bob", "ByondBob"), "Byond Bob", "A linked account didn't get its BYOND key")
	TEST_ASSERT_EQUAL(accounts.link_account("id-bob", code), LINK_USED, "A code worked twice")
	var/new_code = "Byond%20Bob.[num2text(now + 14, 10)].[accounts.code_signature("Byond Bob", now + 14)]"
	TEST_ASSERT_EQUAL(accounts.link_account("id-alice", new_code), LINK_TAKEN, "A second account took a linked key")
	TEST_ASSERT_EQUAL(accounts.link_account("id-alice", "West3436.[num2text(now + 15, 10)].000000000000"), LINK_BAD_CODE, "A badly signed code worked")
	TEST_ASSERT_EQUAL(accounts.link_account("id-alice", "West3436.[num2text(now - 1, 10)].[accounts.code_signature("West3436", now - 1)]"), LINK_EXPIRED, "An expired code worked")
	TEST_ASSERT_EQUAL(accounts.link_account("id-alice", "not a code"), LINK_BAD_CODE, "Text that isn't a code worked")

	TEST_ASSERT(accounts.unlink("id-bob"), "Unlinking failed")
	TEST_ASSERT_EQUAL(accounts.key_for("id-bob", "ByondBob"), "ByondBob@ss14", "An unlinked account didn't get its old key back")

	TEST_ASSERT_EQUAL(accounts.give_key("id-alice2", "Alice"), LINK_TAKEN, "An admin gave away another account's key")
	TEST_ASSERT_EQUAL(accounts.give_key("id-alice2", "Alicia"), LINK_DONE, "An admin couldn't give a key")
	TEST_ASSERT_EQUAL(accounts.key_for("id-alice2", "alice"), "Alicia", "An account didn't get the key an admin gave it")
	TEST_ASSERT_EQUAL(accounts.key_for("id-alice4", "Alice"), "Alice@ss14.3", "An account got a key another account had before")

	// What the SS14 Accounts verb finds, by key or by account ID
	TEST_ASSERT_EQUAL(length(accounts.account_rows("Alicia")), 2, "Looking an account up by key missed its keys")
	TEST_ASSERT_EQUAL(length(accounts.account_rows("id-bob")), 1, "Looking an account up by ID missed its keys")

	fdel(file)
	fdel(players_file)

#endif

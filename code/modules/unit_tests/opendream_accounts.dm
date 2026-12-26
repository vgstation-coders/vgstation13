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
	// A code the BYOND server gives, as opendream_link_codes tests there. The key's period is encoded, as it separates the parts
	var/list/parts = accounts.read_code("Dr%2E+Byond+Bob.14186473.148a08098801")
	TEST_ASSERT_EQUAL(length(parts), 3, "A code for a key with a period couldn't be read")
	TEST_ASSERT_EQUAL(parts[1], "Dr. Byond Bob", "The key in a code was read wrong")
	TEST_ASSERT_EQUAL(accounts.code_signature(parts[1], parts[2]), parts[3], "Link codes aren't signed like the BYOND server's")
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

	// The key an account last had is what it gets when MySQL is down
	accounts.save_key("id-carol", "Carol")
	accounts.save_key("id-carol", "Old Carol")
	TEST_ASSERT_EQUAL(accounts.saved_key("id-carol"), "Old Carol", "The key an account last had wasn't saved")
	accounts.save_key("id-dave", "oldcarol")
	TEST_ASSERT_NULL(accounts.saved_key("id-carol"), "Two accounts have one ckey while MySQL is down")
	var/sql_enabled = config.sql_enabled
	var/failed_connections = SSdbcore.failed_connections
	var/failed_connection_timeout = SSdbcore.failed_connection_timeout
	accounts.sqlite_only = FALSE
	config.sql_enabled = TRUE
	SSdbcore.Disconnect()
	SSdbcore.failed_connections = SSdbcore.FAILED_DB_CONNECTION_CUTOFF + 1 // Makes Connect() fail without trying
	SSdbcore.failed_connection_timeout = world.time + 1 MINUTES
	var/known_key = accounts.key_for("id-dave", "Dave")
	var/new_key = accounts.key_for("id-erin", "Erin")
	config.sql_enabled = sql_enabled
	SSdbcore.failed_connections = failed_connections
	SSdbcore.failed_connection_timeout = failed_connection_timeout
	TEST_ASSERT_EQUAL(known_key, "oldcarol", "A known account didn't get its key while MySQL was down")
	TEST_ASSERT_NULL(new_key, "A new account got a key while MySQL was down")

	fdel(file)
	fdel(players_file)

#endif

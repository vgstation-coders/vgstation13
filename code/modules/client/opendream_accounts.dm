// The key each player plays under on OpenDream, where they log in with an SS14 account instead of a BYOND key.
// OpenDream asks /world/opendream_key() for it when they connect:
// - An account linked to a BYOND key plays under that key, with its characters, bans, notes and ranks. Players link
//   theirs with Link-BYOND-Key and a code from the BYOND server (opendream_link_codes.dm), or from the BYOND link world
//   (tools/byond_link_world) once that has taken its place.
// - Any other account keeps the first key it was given: its SS14 name, or Name@ss14 (then Name@ss14.2 and up) when a
//   BYOND player, an admin or another account has that name's ckey.
// Every key given out is a row of the opendream_accounts table, so no ckey goes to two accounts. The table is in the
// MySQL database when SQL is on, and in data/opendream_accounts.sqlite when it isn't. MySQL takes over the rows that
// file had. It isn't in players2.sqlite, so that the BYOND server's copy of that can replace the one here.
// With SQL on, that file also keeps the key each account last had, so players can still join when MySQL is down. New
// accounts can't: no one could tell whether their name is a BYOND player's.
#ifdef OPENDREAM_KEY_HOOK_EXISTS

// The secret the link codes are signed with
#define BYOND_LINK_SECRET_FILE "config/byond_link_secret.txt"

// What each row's key is to its account
#define ACCOUNT_KEY_BYOND "byond" // A BYOND key the account proved is its own. The account plays under it.
#define ACCOUNT_KEY_GIVEN "given" // The key the server or an admin gave it, which it plays under when it has no BYOND key
#define ACCOUNT_KEY_OLD "old" // A key it had before an admin gave it another, kept so no one else gets that ckey

#define IN_MYSQL 0 // Given to query() in place of a SQLite file

// What /datum/opendream_accounts/proc/link_account() did
#define LINK_DONE 1
#define LINK_NOT_SET_UP 2 // No secret, so no code can be checked
#define LINK_BAD_CODE 3
#define LINK_EXPIRED 4
#define LINK_USED 5
#define LINK_TAKEN 6 // Another account has the key
#define LINK_ALREADY 7 // The account plays under the key already
#define LINK_NO_TABLE 8 // The table couldn't be read or written

var/global/datum/opendream_accounts/opendream_accounts = new

/datum/opendream_accounts
	var/sqlite_file = "data/opendream_accounts.sqlite" // Has the table when SQL is off
	var/players_file = "players2.sqlite" // Has the characters and preferences that show a ckey is taken
	var/sqlite_only = FALSE // Keeps the table in sqlite_file even with SQL on, for unit tests
	var/in_mysql // Whether the table is in MySQL: null until it's ready
	var/preparing = FALSE
	var/saved_keys_ready = FALSE // Whether the table of keys for when MySQL is down is there
	var/giving = FALSE // Whether a new account is being given its key
	var/secret // Of the link codes, or null when linking isn't set up
	var/list/used_codes = list() // The signature of each code used = the last minute it works

/datum/opendream_accounts/New()
	if(fexists(BYOND_LINK_SECRET_FILE))
		var/text = replacetext(replacetext(file2text(BYOND_LINK_SECRET_FILE), "\n", ""), ascii2text(13), "")
		if(length(text) >= 16)
			secret = text

/world/opendream_key(user_id, name)
	return opendream_accounts.key_for("[user_id]", name)

// The key the account plays under, which it's given the first time. If MySQL is down that's the key it last had, or null
// if it's new here.
/datum/opendream_accounts/proc/key_for(user_id, name)
	. = table_key(user_id, name)
	if(!config.sql_enabled || sqlite_only)
		return
	if(.)
		save_key(user_id, .)
		return
	. = saved_key(user_id)
	if(.)
		log_access("The database can't be read, so SS14 account [user_id] gets the key it last had, [.].")

// The key the account has in the table, which it's given the first time. Null if the table can't be read.
/datum/opendream_accounts/proc/table_key(user_id, name)
	if(!ready())
		return null
	. = current_key(user_id)
	if(. != "")
		return
	// One at a time, so an account that connects twice at once isn't given two keys
	UNTIL(!giving)
	giving = TRUE
	. = current_key(user_id)
	if(. == "")
		. = give_first_key(user_id, name)
	giving = FALSE

// The key the account plays under: "" if it has none yet, or null if the table can't be read
/datum/opendream_accounts/proc/current_key(user_id)
	var/list/rows = query("SELECT player_key, kind FROM opendream_accounts WHERE user_id = ?", list(user_id))
	if(!rows)
		return null
	. = ""
	for(var/list/row in rows)
		if(row[2] == ACCOUNT_KEY_BYOND)
			return row[1]
		if(row[2] == ACCOUNT_KEY_GIVEN)
			. = row[1]

// The key the account last had while MySQL could be read, or null
/datum/opendream_accounts/proc/saved_key(user_id)
	if(!saved_keys_ready)
		saved_keys_ready = !!query({"CREATE TABLE IF NOT EXISTS opendream_saved_keys (
			user_id TEXT NOT NULL PRIMARY KEY,
			ckey TEXT NOT NULL UNIQUE,
			player_key TEXT NOT NULL)"}, file = sqlite_file)
	var/list/rows = query("SELECT player_key FROM opendream_saved_keys WHERE user_id = ?", list(user_id), file = sqlite_file)
	if(!length(rows))
		return null
	var/list/row = rows[1]
	return row[1]

// Keeps the key the account has now for when MySQL is down
/datum/opendream_accounts/proc/save_key(user_id, key)
	if(saved_key(user_id) == key)
		return
	if(key)
		// Also takes the ckey from the account that had it before
		query("REPLACE INTO opendream_saved_keys (user_id, ckey, player_key) VALUES (?, ?, ?)", list(user_id, ckey(key), key), file = sqlite_file)
	else
		query("DELETE FROM opendream_saved_keys WHERE user_id = ?", list(user_id), file = sqlite_file)

// Does that after the account's key changed in the table
/datum/opendream_accounts/proc/save_changed_key(user_id)
	if(!in_mysql)
		return
	var/key = current_key(user_id)
	if(!isnull(key))
		save_key(user_id, key)

// Gives a new account its SS14 name, or Name@ss14 and then Name@ss14.2 and up if that name's ckey is taken
/datum/opendream_accounts/proc/give_first_key(user_id, name)
	if(!ckey(name))
		return null
	for(var/n in 1 to 10)
		var/key = name
		if(n == 2)
			key = "[name]@ss14"
		else if(n > 2)
			key = "[name]@ss14.[n - 1]"
		var/free = ckey_free(ckey(key))
		if(isnull(free))
			return null
		if(free && query("INSERT INTO opendream_accounts (ckey, player_key, user_id, kind) VALUES (?, ?, ?, ?)", list(ckey(key), key, user_id, ACCOUNT_KEY_GIVEN)))
			return key
	return null

// Whether a new account can have the ckey: no account has it, and it isn't an admin's or a BYOND player's.
// Null if that can't be told.
/datum/opendream_accounts/proc/ckey_free(wanted)
	if(admin_datums[wanted])
		return FALSE
	var/list/rows = query("SELECT 1 FROM opendream_accounts WHERE ckey = ?", list(wanted))
	if(rows && !rows.len)
		// Characters or preferences saved under it
		rows = query("SELECT 1 FROM client WHERE ckey = ? UNION ALL SELECT 1 FROM players WHERE player_ckey = ?", list(wanted, wanted), file = players_file)
	if(rows && !rows.len && in_mysql)
		// Everyone who played on the BYOND server
		rows = query("SELECT 1 FROM erro_player WHERE ckey = ?", list(wanted))
	if(!rows)
		return null
	return !rows.len

// Links the account to the BYOND key in a link code. Returns one of the LINK_ defines.
/datum/opendream_accounts/proc/link_account(user_id, code)
	if(!secret)
		return LINK_NOT_SET_UP
	var/list/parts = read_code(code)
	if(!parts || parts[3] != code_signature(parts[1], parts[2]))
		return LINK_BAD_CODE
	var/key = parts[1]
	var/now = round(world.realtime / 600)
	if(parts[2] < now)
		return LINK_EXPIRED
	if(used_codes[parts[3]])
		return LINK_USED
	if(!ready())
		return LINK_NO_TABLE
	var/list/rows = query("SELECT user_id, kind FROM opendream_accounts WHERE ckey = ?", list(ckey(key)))
	if(!rows)
		return LINK_NO_TABLE
	var/list/row = rows.len ? rows[1] : null
	if(row && row[1] != user_id)
		return LINK_TAKEN
	if(row && row[2] != ACCOUNT_KEY_OLD)
		return LINK_ALREADY
	// An account has one BYOND key at a time
	if(!query("DELETE FROM opendream_accounts WHERE user_id = ? AND kind = ?", list(user_id, ACCOUNT_KEY_BYOND)))
		return LINK_NO_TABLE
	if(row) // A key an admin moved it off before
		rows = query("UPDATE opendream_accounts SET player_key = ?, kind = ? WHERE ckey = ?", list(key, ACCOUNT_KEY_BYOND, ckey(key)))
	else
		// Fails if another account was given the ckey since
		rows = query("INSERT INTO opendream_accounts (ckey, player_key, user_id, kind) VALUES (?, ?, ?, ?)", list(ckey(key), key, user_id, ACCOUNT_KEY_BYOND))
	if(!rows)
		return LINK_TAKEN
	var/list/expired = list()
	for(var/used in used_codes)
		if(used_codes[used] < now)
			expired += used
	used_codes -= expired
	used_codes[parts[3]] = parts[2]
	save_changed_key(user_id)
	return LINK_DONE

// A link code, <url_encode(key)>.<last minute it works>.<signature>, as list(key, minute, signature), or null if it
// isn't one. Minutes are round(world.realtime / 600).
/datum/opendream_accounts/proc/read_code(code)
	var/list/parts = splittext(replacetext(replacetext(trim("[code]"), " ", ""), "\"", ""), ".")
	if(parts.len != 3)
		return null
	var/key = url_decode(parts[1])
	var/minute = text2num(parts[2])
	if(!ckey(key) || !minute)
		return null
	return list(key, minute, lowertext(parts[3]))

// Must match byond_link_code() in opendream_link_codes.dm and link_signature() in tools/byond_link_world/byond_link_world.dm
/datum/opendream_accounts/proc/code_signature(key, minute)
	return copytext(md5("[secret]|[key]|[num2text(minute, 10)]|[secret]"), 1, 13)

// When the player's account was made, as YYYY-MM-DD, or null if that isn't known. byond_date is what byond.com's page for
// their key gave. It's only theirs if they proved the key is, and isn't a date if there's no such page.
/datum/opendream_accounts/proc/joined_date(client/player, byond_date)
	var/list/rows = ready() && query("SELECT 1 FROM opendream_accounts WHERE user_id = ? AND kind = ?", list(player.opendream_user_id, ACCOUNT_KEY_BYOND))
	if(!length(rows))
		return player.opendream_account_created
	var/static/regex/date = regex(@"^\d{4}-\d{2}-\d{2}$")
	return istext(byond_date) && date.Find(byond_date) ? byond_date : null

// Takes away the account's BYOND key. FALSE if the table can't be written.
/datum/opendream_accounts/proc/unlink(user_id)
	if(!ready() || !query("DELETE FROM opendream_accounts WHERE user_id = ? AND kind = ?", list(user_id, ACCOUNT_KEY_BYOND)))
		return FALSE
	save_changed_key(user_id)
	return TRUE

// Makes the key the one the account plays under when it has no BYOND key. Returns LINK_DONE, LINK_TAKEN, LINK_ALREADY
// or LINK_NO_TABLE.
/datum/opendream_accounts/proc/give_key(user_id, key)
	if(!ckey(key))
		return LINK_TAKEN
	if(!ready())
		return LINK_NO_TABLE
	var/list/rows = query("SELECT user_id, kind FROM opendream_accounts WHERE ckey = ?", list(ckey(key)))
	if(!rows)
		return LINK_NO_TABLE
	var/list/row = rows.len ? rows[1] : null
	if(row && row[1] != user_id)
		return LINK_TAKEN
	if(row && row[2] != ACCOUNT_KEY_OLD)
		return LINK_ALREADY
	if(!query("UPDATE opendream_accounts SET kind = ? WHERE user_id = ? AND kind = ?", list(ACCOUNT_KEY_OLD, user_id, ACCOUNT_KEY_GIVEN)))
		return LINK_NO_TABLE
	if(row)
		rows = query("UPDATE opendream_accounts SET player_key = ?, kind = ? WHERE ckey = ?", list(key, ACCOUNT_KEY_GIVEN, ckey(key)))
	else
		rows = query("INSERT INTO opendream_accounts (ckey, player_key, user_id, kind) VALUES (?, ?, ?, ?)", list(ckey(key), key, user_id, ACCOUNT_KEY_GIVEN))
	if(!rows)
		return LINK_NO_TABLE
	save_changed_key(user_id)
	return LINK_DONE

// The keys of the account that has the key, or of the account with that SS14 ID, as rows of
// list(ckey, key, account ID, kind, created). Empty if there's no such account, or null if the table can't be read.
/datum/opendream_accounts/proc/account_rows(search)
	if(!ready())
		return null
	var/user_id = "[search]"
	var/list/rows = query("SELECT user_id FROM opendream_accounts WHERE ckey = ?", list(ckey(search)))
	if(!rows)
		return null
	if(rows.len)
		var/list/row = rows[1]
		user_id = row[1]
	return query("SELECT ckey, player_key, user_id, kind, created FROM opendream_accounts WHERE user_id = ?", list(user_id))

// Makes the table where it belongs if it isn't there. FALSE if that database can't be reached.
/datum/opendream_accounts/proc/ready()
	UNTIL(!preparing)
	// vg's own setup copies in the empty database only if there's no file yet, and any query here would make one
	if(players_file == "players2.sqlite" && !fexists(players_file) && fexists("players2_empty.sqlite"))
		fcopy("players2_empty.sqlite", players_file)
	var/mysql = config.sql_enabled && !sqlite_only
	if(mysql && (!SSdbcore || !SSdbcore.Connect()))
		return FALSE
	if(in_mysql == mysql)
		return TRUE
	preparing = TRUE
	. = mysql ? prepare_mysql() : prepare_sqlite()
	if(.)
		in_mysql = mysql
	preparing = FALSE

/datum/opendream_accounts/proc/prepare_sqlite()
	return query({"CREATE TABLE IF NOT EXISTS opendream_accounts (
		ckey TEXT NOT NULL PRIMARY KEY,
		player_key TEXT NOT NULL,
		user_id TEXT NOT NULL,
		kind TEXT NOT NULL,
		created TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)"}, file = sqlite_file) \
		&& query("CREATE INDEX IF NOT EXISTS opendream_accounts_user_id ON opendream_accounts (user_id)", file = sqlite_file)

/datum/opendream_accounts/proc/prepare_mysql()
	if(!query({"CREATE TABLE IF NOT EXISTS opendream_accounts (
		ckey VARCHAR(64) NOT NULL PRIMARY KEY,
		player_key VARCHAR(64) NOT NULL,
		user_id VARCHAR(36) NOT NULL,
		kind VARCHAR(8) NOT NULL,
		created DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
		INDEX (user_id)) ENGINE=InnoDB"}, file = IN_MYSQL))
		return FALSE
	// Move over the rows kept in SQLite while SQL was off
	var/list/rows = query("SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'opendream_accounts'", file = sqlite_file)
	if(rows && rows.len)
		rows = query("SELECT ckey, player_key, user_id, kind, created FROM opendream_accounts", file = sqlite_file)
	if(!rows || !rows.len)
		return TRUE
	var/moved = 0
	for(var/first in 1 to rows.len step 100)
		var/list/batch = rows.Copy(first, min(first + 100, rows.len + 1))
		var/list/marks = list()
		var/list/ckeys = list()
		for(var/list/row in batch)
			marks += "?"
			ckeys += row[1]
		var/list/byond_players = query("SELECT ckey FROM erro_player WHERE ckey IN ([jointext(marks, ", ")])", ckeys, file = IN_MYSQL)
		if(!byond_players)
			return FALSE
		var/list/taken = list()
		for(var/list/row in byond_players)
			taken[row[1]] = TRUE
		var/list/values = list()
		var/list/arguments = list()
		for(var/list/row in batch)
			// Without the database, no one could tell that these are a BYOND player's or an admin's. Only a link code
			// proves whose they are, so the account is given another key.
			if(row[4] != ACCOUNT_KEY_BYOND && (taken[row[1]] || admin_datums[row[1]]))
				log_sql("SS14 account [row[3]] loses the key [row[2]], which a BYOND player or an admin has.")
				continue
			values += "(?, ?, ?, ?, ?)"
			arguments += row
		if(!values.len)
			continue
		// A ckey MySQL already has keeps its row there
		if(!query("INSERT IGNORE INTO opendream_accounts (ckey, player_key, user_id, kind, created) VALUES [jointext(values, ", ")]", arguments, file = IN_MYSQL))
			return FALSE
		moved += values.len
	query("DELETE FROM opendream_accounts", file = sqlite_file)
	log_sql("Moved [moved] of [rows.len] OpenDream accounts from [sqlite_file] to the database.")
	return TRUE

// Runs a statement, with a ? for each of the arguments, on a SQLite file or IN_MYSQL, or wherever the table is if
// neither is given. Returns its rows, each a list of its columns, or null if it failed.
/datum/opendream_accounts/proc/query(sql, list/arguments = list(), file)
	if(isnull(file))
		file = in_mysql ? IN_MYSQL : sqlite_file
	if(file != IN_MYSQL)
		var/database/query/sqlite_query = new
		sqlite_query.Add(arglist(list(sql) + arguments))
		if(!sqlite_query.Execute(file))
			log_sql("[sqlite_query.ErrorMsg()] | Query used: [sql]")
			return null
		. = list()
		var/list/columns = sqlite_query.Columns()
		while(sqlite_query.NextRow())
			var/list/row = list()
			for(var/i in 1 to columns.len) // Counted from 1, in BYOND too
				row += sqlite_query.GetColumn(i)
			. += list(row)
		return

	// rust-g takes :names, not ?
	var/list/named = list()
	var/at = findtext(sql, "?")
	while(at)
		named["a[named.len + 1]"] = arguments[named.len + 1]
		sql = "[copytext(sql, 1, at)]:a[named.len][copytext(sql, at + 1)]"
		at = findtext(sql, "?", at)
	var/datum/DBQuery/mysql_query = SSdbcore.NewQuery(sql, named)
	if(!mysql_query.Execute())
		qdel(mysql_query)
		return null
	. = list()
	while(mysql_query.NextRow())
		. += list(mysql_query.item.Copy())
	qdel(mysql_query)

/client/var/next_link_try = 0

/client/verb/link_byond_key(code as text|null)
	set name = "Link-BYOND-Key"
	set category = "OOC"
	set desc = "Play under your BYOND key, with a code from /vg/station on BYOND"
	if(!code)
		code = input(src, "Enter the code /vg/station on BYOND gave you.", "Link BYOND Key") as text|null
		if(!code)
			return
	if(world.time < next_link_try)
		to_chat(src, "<span class='warning'>Wait a few seconds before trying another code.</span>")
		return
	next_link_try = world.time + 3 SECONDS
	var/list/parts = opendream_accounts.read_code(code)
	var/linked_key = parts ? parts[1] : null
	switch(opendream_user_id ? opendream_accounts.link_account(opendream_user_id, code) : LINK_NOT_SET_UP)
		if(LINK_DONE)
			var/message = "[key_name(src)] (SS14 account [opendream_user_id]) linked BYOND key [linked_key]."
			log_admin(message)
			message_admins(message)
			if(istype(mob, /mob/new_player))
				to_chat(src, "<span class='notice'>Linked to [linked_key]. Reconnecting as [linked_key]...</span>")
				winset(src, null, "command=.reconnect")
			else
				to_chat(src, "<span class='notice'>Linked to [linked_key]. You'll play as [linked_key] when you next connect.</span>")
		if(LINK_NOT_SET_UP)
			to_chat(src, "<span class='warning'>Linking isn't set up on this server.</span>")
		if(LINK_BAD_CODE)
			to_chat(src, "<span class='warning'>That code isn't right. Check it, or get a new one.</span>")
		if(LINK_EXPIRED)
			to_chat(src, "<span class='warning'>That code has expired. Get a new one from /vg/station on BYOND.</span>")
		if(LINK_USED)
			to_chat(src, "<span class='warning'>That code was already used. Get a new one from /vg/station on BYOND.</span>")
		if(LINK_TAKEN)
			to_chat(src, "<span class='warning'>Another account plays as [linked_key] here. Ask an admin to move it to you.</span>")
		if(LINK_ALREADY)
			to_chat(src, "<span class='notice'>You already play as [linked_key].</span>")
		if(LINK_NO_TABLE)
			to_chat(src, "<span class='warning'>The server can't reach its account list. Try again later.</span>")

/client/New()
	. = ..()
	if(src && findtext(key, "@ss14"))
		to_chat(src, "<span class='info'>A BYOND player has your SS14 name here. If that's you, join /vg/station on BYOND for a code (OOC &gt; OpenDream-Link-Code), then use OOC &gt; Link-BYOND-Key here.</span>")

/client/add_admin_verbs()
	..()
	if(holder && (holder.rights & R_ADMIN))
		verbs += /client/proc/opendream_accounts_panel

/client/remove_admin_verbs()
	..()
	verbs -= /client/proc/opendream_accounts_panel

/client/proc/opendream_accounts_panel()
	set name = "SS14 Accounts"
	set category = "Admin"
	set desc = "Find the SS14 account behind a key, and change the key it plays under"
	if(!check_rights(R_ADMIN))
		return
	var/search = input(src, "A key, or an SS14 account ID", "SS14 Accounts") as text|null
	if(!search)
		return
	var/list/rows = opendream_accounts.account_rows(search)
	if(!rows)
		to_chat(src, "<span class='warning'>The account list can't be read.</span>")
		return
	if(!rows.len)
		to_chat(src, "<span class='warning'>No SS14 account has played as [search].</span>")
		return
	var/list/first = rows[1]
	var/user_id = first[3]
	var/byond_key
	var/given_key
	var/list/keys = list()
	for(var/list/row in rows)
		switch(row[4])
			if(ACCOUNT_KEY_BYOND)
				byond_key = row[2]
				keys += "[row[2]] (BYOND key, linked [row[5]])"
			if(ACCOUNT_KEY_GIVEN)
				given_key = row[2]
				keys += "[row[2]] (given [row[5]])"
			else
				keys += "[row[2]] (earlier)"
	to_chat(src, "<span class='info'>SS14 account [user_id] plays as [byond_key || given_key]. Its keys: [jointext(keys, ", ")]</span>")

	var/list/actions = list()
	if(byond_key)
		actions += "Unlink [byond_key]"
	if(check_rights(R_PERMISSIONS, FALSE))
		actions += "Give it a key"
	var/action = input(src, "What should happen to SS14 account [user_id]?", "SS14 Accounts") as null|anything in actions
	if(!action)
		return
	var/message
	if(action == "Give it a key")
		var/new_key = input(src, "The key it plays under when it isn't linked to a BYOND key", "SS14 Accounts") as text|null
		if(!new_key)
			return
		switch(opendream_accounts.give_key(user_id, new_key))
			if(LINK_DONE)
				message = "[key_name(src)] gave SS14 account [user_id] the key [new_key]."
			if(LINK_TAKEN)
				to_chat(src, "<span class='warning'>Another account has that key.</span>")
			if(LINK_ALREADY)
				to_chat(src, "<span class='warning'>It has that key already.</span>")
			else
				to_chat(src, "<span class='warning'>The account list can't be written.</span>")
	else if(opendream_accounts.unlink(user_id))
		message = "[key_name(src)] unlinked SS14 account [user_id] from BYOND key [byond_key]."
	else
		to_chat(src, "<span class='warning'>The account list can't be written.</span>")
	if(message)
		log_admin(message)
		message_admins("[message] It takes effect when they reconnect.")

#undef BYOND_LINK_SECRET_FILE
#undef ACCOUNT_KEY_BYOND
#undef ACCOUNT_KEY_GIVEN
#undef ACCOUNT_KEY_OLD
#undef IN_MYSQL

#endif

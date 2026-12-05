/*
 * Overtime Credits ledger.
 *
 * Lives in the preferences SQLite database (players2.sqlite), because that database is always present and its
 * migrations run on every server start. The tables are created by migration SS13_Prefs/031.
 *
 *	seeding_ledger	one row per ckey: balance, lifetime totals, today's and this month's earnings, the current play
 *					session, last picks, and the keepsakes the player has turned off
 *	seeding_steps	population steps reached each day (bonuses pay once a day, and the log is useful for tuning)
 */

/proc/seeding_schema_sql()
	return list(
		{"CREATE TABLE IF NOT EXISTS `seeding_ledger` (
	`ckey`				TEXT NOT NULL PRIMARY KEY,
	`credits`			REAL NOT NULL DEFAULT 0,
	`lifetime_credits`	REAL NOT NULL DEFAULT 0,
	`lifetime_minutes`	INTEGER NOT NULL DEFAULT 0,
	`day`				TEXT NOT NULL DEFAULT '',
	`credits_today`		REAL NOT NULL DEFAULT 0,
	`month`				TEXT NOT NULL DEFAULT '',
	`credits_month`		REAL NOT NULL DEFAULT 0,
	`session_minutes`	INTEGER NOT NULL DEFAULT 0,
	`last_seen`			INTEGER NOT NULL DEFAULT 0,
	`last_picks`		TEXT NOT NULL DEFAULT '',
	`keepsakes_off`		TEXT NOT NULL DEFAULT ''
);"},
		"CREATE INDEX IF NOT EXISTS `seeding_ledger_month` ON `seeding_ledger` (`month`, `credits_month`);",
		{"CREATE TABLE IF NOT EXISTS `seeding_steps` (
	`day`			TEXT NOT NULL,
	`step`			INTEGER NOT NULL,
	`reached_at`	INTEGER NOT NULL,
	`players`		INTEGER NOT NULL,
	PRIMARY KEY (`day`, `step`)
);"},
	)

/datum/seeding_record
	var/ckey
	var/credits = 0				// spendable balance
	var/lifetime_credits = 0
	var/lifetime_minutes = 0	// minutes played under the target, ever
	var/day = ""				// day that credits_today belongs to
	var/credits_today = 0		// everything earned today, step bonuses included; drives the soft cap
	var/month = ""				// month that credits_month belongs to, "YYYY-MM"
	var/credits_month = 0		// everything earned this month; unlocks keepsakes and ranks the monthly leaderboard
	var/session_minutes = 0		// minutes played under the target in the current session; gates step bonuses
	var/last_seen = 0			// SEEDING_NOW_MINUTES when the player was last counted as active
	var/last_picks = ""			// offer ids the player last bought, comma-separated; ticked again in the window
	var/keepsakes_off = ""		// keepsake ids the player doesn't want handed out, comma-separated

// Adds credits to the balance and to today's and this month's earnings, starting new counts if the day or month has
// changed. today is a seeding_day().
/datum/seeding_record/proc/earn(var/amount, var/today)
	if(day != today)
		day = today
		credits_today = 0
	var/this_month = seeding_month(today)
	if(month != this_month)
		month = this_month
		credits_month = 0
	credits += amount
	lifetime_credits += amount
	credits_today += amount
	credits_month += amount

// Today's earnings, or 0 if the record was last credited on an earlier day.
/datum/seeding_record/proc/earned_on(var/today)
	return day == today ? credits_today : 0

// This month's earnings, or 0 if the record was last credited in an earlier month. this_month is a seeding_month().
/datum/seeding_record/proc/earned_in(var/this_month)
	return month == this_month ? credits_month : 0

/datum/seeding_ledger
	var/db = "players2.sqlite"
	var/list/records = list()	// ckey -> /datum/seeding_record, loaded on first use

/datum/seeding_ledger/New(var/db_file)
	..()
	if(db_file)
		db = db_file

/datum/seeding_ledger/proc/run_query(var/database/query/q, var/context)
	if(q.Execute(db))
		return TRUE
	log_sql("Overtime Credits ([context]): [q.ErrorMsg()]")
	return FALSE

/datum/seeding_ledger/proc/get_record(var/ckey)
	if(!ckey)
		return null
	var/datum/seeding_record/R = records[ckey]
	if(R)
		return R
	R = new
	R.ckey = ckey
	var/database/query/q = new
	q.Add("SELECT credits, lifetime_credits, lifetime_minutes, day, credits_today, month, credits_month, session_minutes, last_seen, last_picks, keepsakes_off FROM seeding_ledger WHERE ckey = ?", ckey)
	if(run_query(q, "load [ckey]") && q.NextRow())
		var/list/row = q.GetRowData()
		R.credits = text2num(row["credits"]) || 0
		R.lifetime_credits = text2num(row["lifetime_credits"]) || 0
		R.lifetime_minutes = text2num(row["lifetime_minutes"]) || 0
		R.day = row["day"] ? "[row["day"]]" : ""
		R.credits_today = text2num(row["credits_today"]) || 0
		R.month = row["month"] ? "[row["month"]]" : ""
		R.credits_month = text2num(row["credits_month"]) || 0
		R.session_minutes = text2num(row["session_minutes"]) || 0
		R.last_seen = text2num(row["last_seen"]) || 0
		R.last_picks = row["last_picks"] ? "[row["last_picks"]]" : ""
		R.keepsakes_off = row["keepsakes_off"] ? "[row["keepsakes_off"]]" : ""
	records[ckey] = R
	return R

/datum/seeding_ledger/proc/save_record(var/datum/seeding_record/R)
	var/database/query/insert = new
	insert.Add("INSERT OR IGNORE INTO seeding_ledger (ckey) VALUES (?)", R.ckey)
	if(!run_query(insert, "create [R.ckey]"))
		return FALSE
	var/database/query/update = new
	update.Add("UPDATE seeding_ledger SET credits = ?, lifetime_credits = ?, lifetime_minutes = ?, day = ?, credits_today = ?, month = ?, credits_month = ?, session_minutes = ?, last_seen = ?, last_picks = ?, keepsakes_off = ? WHERE ckey = ?",
		R.credits, R.lifetime_credits, R.lifetime_minutes, R.day, R.credits_today, R.month, R.credits_month, R.session_minutes, R.last_seen, R.last_picks, R.keepsakes_off, R.ckey)
	return run_query(update, "save [R.ckey]")

// The month's top earners, best first: a list of list("ckey", "credits").
/datum/seeding_ledger/proc/top_earners(var/this_month, var/count = 5)
	. = list()
	var/database/query/q = new
	q.Add("SELECT ckey, credits_month FROM seeding_ledger WHERE month = ? AND credits_month > 0 ORDER BY credits_month DESC, ckey LIMIT ?", this_month, count)
	if(!run_query(q, "top earners [this_month]"))
		return
	while(q.NextRow())
		var/list/row = q.GetRowData()
		. += list(list("ckey" = "[row["ckey"]]", "credits" = text2num(row["credits_month"]) || 0))

/datum/seeding_ledger/proc/steps_reached(var/day)
	. = list()
	var/database/query/q = new
	q.Add("SELECT step FROM seeding_steps WHERE day = ?", day)
	if(!run_query(q, "steps [day]"))
		return
	while(q.NextRow())
		var/list/row = q.GetRowData()
		. += text2num(row["step"])

/datum/seeding_ledger/proc/record_step(var/day, var/pop_step, var/players, var/now_minutes)
	var/database/query/q = new
	q.Add("INSERT OR IGNORE INTO seeding_steps (day, step, reached_at, players) VALUES (?, ?, ?, ?)", day, pop_step, now_minutes, players)
	return run_query(q, "step [day] [pop_step]")

/datum/unit_test/highscores/start()
	var/datum/persistence_task/highscores/task = SSpersistence_tasks.tasks["/datum/persistence_task/highscores"]
	task.file_path = "data/persistence/money_highscores_test.json"
	task.clear_records()

	var/list/records = list(
		new /datum/data/record/money("somebody", "Assistant", 40000),
		new /datum/data/record/money("a condom", "Captain", 35000),
		new /datum/data/record/money("this should not appear", "Nobody", 10000),
		new /datum/data/record/money("cuban pete", "Miner", 50000),
		new /datum/data/record/money("pedro cubano", "Miner", 30000),
		new /datum/data/record/money("frank sinatra", "Miner", 9999999),
	)

	task.insert_records(records)

	// The five richest, richest first
	var/list/expected_cash = list(9999999, 50000, 40000, 35000, 30000)
	var/list/expected_roles = list("Miner", "Miner", "Assistant", "Captain", "Miner")
	TEST_ASSERT(task.data.len >= 5, "[task.name] kept [task.data.len] entries out of six, expected five")
	for(var/i in 1 to 5)
		var/datum/data/record/money/record = task.data[i]
		TEST_ASSERT_EQUAL(record.fields["cash"], expected_cash[i], "Wrong cash for highscore #[i].")
		TEST_ASSERT_EQUAL(record.fields["role"], expected_roles[i], "Wrong role for highscore #[i].")
	if(task.data.len > 5)
		TEST_FAIL("[task.name] is storing more than five entries. Len: [task.data.len]")

	// They survive being saved and loaded again
	task.on_shutdown()
	task.on_init()

	TEST_ASSERT(task.data.len >= 5, "[task.name] loaded [task.data.len] entries back, expected five")
	for(var/i in 1 to 5)
		var/datum/data/record/money/record = task.data[i]
		TEST_ASSERT_EQUAL(record.fields["cash"], expected_cash[i], "Wrong cash for highscore #[i] after saving and loading.")

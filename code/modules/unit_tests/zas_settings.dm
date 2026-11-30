/datum/unit_test/zas_settings/start()
	// Skip config I/O so the test does not read or create config/ZAS.txt.
	var/ZAS_Settings/test_settings = new /ZAS_Settings(FALSE)
	var/setting_id = "/datum/ZAS_Setting/airflow_push"
	var/unknown_id = "not_a_real_zas_setting"

	// Typepath and string ids resolve to the same setting.
	ASSERT(test_settings.Set(/datum/ZAS_Setting/airflow_push, 1))
	ASSERT(test_settings.Get(/datum/ZAS_Setting/airflow_push) == 1)
	ASSERT(test_settings.Get(setting_id) == 1)
	ASSERT(test_settings.Set(setting_id, 0))
	ASSERT(test_settings.Get(setting_id) == 0)
	ASSERT(test_settings.Get(/datum/ZAS_Setting/airflow_push) == 0)

	// Unknown ids do not crash or create settings. B1-B3.
	ASSERT(!test_settings.settings[unknown_id])
	ASSERT(isnull(test_settings.Get(unknown_id)))
	ASSERT(!test_settings.Set(unknown_id, 1))
	ASSERT(!test_settings.SetFromConfig(unknown_id, "1"))
	ASSERT(!test_settings.ChangeSetting(null, unknown_id))
	ASSERT(isnull(test_settings.Get(unknown_id)))

	// Config parsing uses the same id form as Save() writes.
	ASSERT(test_settings.SetFromConfig(setting_id, "1"))
	ASSERT(test_settings.Get(setting_id) == 1)

	for(var/id in test_settings.settings)
		qdel(test_settings.settings[id])
	qdel(test_settings)

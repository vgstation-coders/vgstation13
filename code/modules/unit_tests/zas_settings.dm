/datum/unit_test/zas_settings/start()
	var/ZAS_Settings/test_settings = new
	var/setting_id = "/datum/ZAS_Setting/airflow_push"
	var/unknown_id = "not_a_real_zas_setting"

	// Typepath and string ids resolve to the same setting.
	ASSERT(test_settings.Set(/datum/ZAS_Setting/airflow_push, 1))
	ASSERT(test_settings.Get(/datum/ZAS_Setting/airflow_push) == 1)
	ASSERT(test_settings.Get(setting_id) == 1)
	ASSERT(test_settings.Set(setting_id, 0))
	ASSERT(test_settings.Get(setting_id) == 0)

	// Unknown ids do not crash or create settings. B1-B3.
	ASSERT(isnull(test_settings.Get(unknown_id)))
	ASSERT(!test_settings.Set(unknown_id, 1))
	ASSERT(!test_settings.SetFromConfig(unknown_id, "1"))
	ASSERT(!test_settings.ChangeSetting(null, unknown_id))
	ASSERT(isnull(test_settings.Get(unknown_id)))

	// Config parsing uses the same id form as Save() writes.
	ASSERT(test_settings.SetFromConfig(setting_id, "1"))
	ASSERT(test_settings.Get(setting_id) == 1)

	qdel(test_settings)

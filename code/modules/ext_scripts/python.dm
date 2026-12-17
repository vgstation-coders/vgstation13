/proc/escape_shell_arg(var/arg)
	// RCE prevention
	// - Encloses arg in single quotes
	// - Escapes single quotes
	// Also escapes %, ! on windows
	if(world.system_type == MS_WINDOWS)
		arg = replacetext(arg, "^", "^^") // Escape char
		arg = replacetext(arg, "%", "%%") // %PATH% -> %%PATH%%
		arg = replacetext(arg, "!", "^!") // !PATH!, delayed variable expansion on Windows
		arg = replacetext(arg, "\"", "^\"")
		arg = "\"[arg]\""
	else
		// Nothing is special inside POSIX single quotes, backslash included, so the
		// only way to carry a single quote is to close the string, emit an escaped
		// quote and reopen it: ' becomes '\''
		arg = replacetext(arg, "'", "'\\''")
		arg = "'[arg]'"
	return arg

/proc/ext_python(var/script, var/arguments, var/scriptsprefix = 1, var/log_command=0)
	if(scriptsprefix)
		script = "scripts/" + script

	if(world.system_type == MS_WINDOWS)
		script = replacetext(script, "/", "\\")

	var/command = config.python_path + " " + script + " " + arguments
	if(log_command)
		testing(command)
	return shell(command)

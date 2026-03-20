package main


Command_Error :: enum {
	None = 0,
	No_Command,
	Invalid_Command,
	Missing_Command_Argument,
}

Command_Build :: struct {
	option: Option,
}

Command_Format :: struct {
	option: Option,
}

Command_LS :: struct {
	log_file_path: string,
}

Command_Help :: struct {}

Command_Version :: struct {}

Command :: union {
	Command_Build,
	Command_Format,
	Command_LS,
	Command_Help,
	Command_Version,
}

parse_commandline_args :: proc(args: []string) -> (cmd: Command, err: Command_Error) {
	if len(args) == 0 {
		return cmd, .No_Command
	}

	switch args[0] {
	case "help":
		cmd = Command_Help{}
	case "version":
		cmd = Command_Version{}
	case "build":
		cmd = parse_build_command(args[1:]) or_return
	case "fmt":
		cmd = parse_format_command(args[1:]) or_return
	case "ls":
		cmd = parse_language_server_command(args[1:]) or_return
	case:
		return cmd, .Invalid_Command
	}

	return cmd, nil
}

parse_build_command :: proc(args: []string) -> (cmd: Command_Build, err: Command_Error) {
	if len(args) == 0 {
		return cmd, .Missing_Command_Argument
	}

	option: Option
	switch args[0] {
	case "-f", "--file":
		if len(args) < 2 {
			return cmd, .Missing_Command_Argument
		}
		filename := args[1]
		option = Option_File {
			name = filename,
		}
	case "-p", "--package":
		package_dir: string
		if len(args) == 1 {
			package_dir = "."
		} else {
			package_dir = args[1]
		}
		option = Option_Package {
			path = package_dir,
		}
	case "-w", "--workspace":
		workspace_dir: string
		if len(args) == 1 {
			workspace_dir = "."
		} else {
			workspace_dir = args[1]
		}
		option = Option_Workspace {
			path = workspace_dir,
		}
	}

	cmd = Command_Build{option}
	return cmd, nil
}

parse_format_command :: proc(args: []string) -> (cmd: Command_Format, err: Command_Error) {
	if len(args) == 0 {
		return cmd, .Missing_Command_Argument
	}

	option: Option
	switch args[0] {
	case "-f", "--file":
		if len(args) < 2 {
			return cmd, .Missing_Command_Argument
		}
		filename := args[1]
		option = Option_File {
			name = filename,
		}
	case "-p", "--package":
		package_dir: string
		if len(args) == 1 {
			package_dir = "."
		} else {
			package_dir = args[1]
		}
		option = Option_Package {
			path = package_dir,
		}
	case "-w", "--workspace":
		workspace_dir: string
		if len(args) == 1 {
			workspace_dir = "."
		} else {
			workspace_dir = args[1]
		}
		option = Option_Workspace {
			path = workspace_dir,
		}
	}

	cmd = Command_Format{option}
	return cmd, nil
}

parse_language_server_command :: proc(args: []string) -> (cmd: Command_LS, err: Command_Error) {
	remaining := args
	for len(remaining) > 0 {
		switch remaining[0] {
		case "--log":
			if len(remaining) < 2 {
				return cmd, .Missing_Command_Argument
			}
			cmd.log_file_path = remaining[1]
			remaining = remaining[2:]
		case:
			return cmd, .Invalid_Command
		}
	}
	return cmd, nil
}


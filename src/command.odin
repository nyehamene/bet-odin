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
		return nil, .No_Command
	}

	switch args[0] {
	case "help":
		return Command_Help{}, nil
	case "version":
		return Command_Version{}, nil
	case "build":
		c := Command_Build{}
		cmd = c
		parse_build_command(&c, args[1:]) or_return
		return c, nil
	case "fmt":
		c := Command_Format{}
		cmd = c
		parse_format_command(&c, args[1:]) or_return
		return c, nil
	case "ls":
		c := Command_LS{}
		cmd = c
		parse_language_server_command(&c, args[1:]) or_return
		return c, nil
	case:
		return nil, .Invalid_Command
	}
}

parse_build_command :: proc(cmd: ^Command_Build, args: []string) -> Command_Error {
	assert(cmd != nil)

	if len(args) == 0 {
		return .Missing_Command_Argument
	}

	option: Option
	switch args[0] {
	case "-f", "--file":
		if len(args) < 2 {
			return .Missing_Command_Argument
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

	cmd^ = Command_Build{option}
	return nil
}

parse_format_command :: proc(cmd: ^Command_Format, args: []string) -> Command_Error {
	assert(cmd != nil)

	if len(args) == 0 {
		return .Missing_Command_Argument
	}

	option: Option
	switch args[0] {
	case "-f", "--file":
		if len(args) < 2 {
			return .Missing_Command_Argument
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

	cmd^ = Command_Format{option}
	return nil
}

parse_language_server_command :: proc(cmd: ^Command_LS, args: []string) -> Command_Error {
	assert(cmd != nil)

	if len(args) == 0 {
		return nil
	}

	switch args[0] {
	case "--log":
		if len(args) < 2 {
			return .Missing_Command_Argument
		}
		cmd.log_file_path = args[1]
	case:
		return .Invalid_Command
	}
	return nil
}


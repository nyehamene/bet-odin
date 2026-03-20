package main


Command_Error :: enum {
	None = 0,
	No_Command,
	Invalid_Command,
	Missing_Command_Argument,
}

Build :: struct {
	option: Option,
}

Format :: struct {
	option: Option,
}

Language_Server :: struct {
	log_file_path: string,
}

Help :: struct {}

Version :: struct {}

Command :: union {
	Build,
	Format,
	Language_Server,
	Help,
	Version,
}

parse_commandline_args :: proc(args: []string) -> (cmd: Command, err: Command_Error) {
	if len(args) == 0 {
		return cmd, .No_Command
	}

	switch args[0] {
	case "help":
		cmd = Help{}
	case "version":
		cmd = Version{}
	case "build":
		cmd = parse_build_command(args[1:]) or_return
	case "fmt":
		cmd = parse_format_command(args[1:]) or_return
	case "languageserver":
		cmd = parse_language_server_command(args[1:]) or_return
	case:
		return cmd, .Invalid_Command
	}

	return cmd, nil
}

parse_build_command :: proc(args: []string) -> (cmd: Build, err: Command_Error) {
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

	cmd = Build{option}
	return cmd, nil
}

parse_format_command :: proc(args: []string) -> (cmd: Format, err: Command_Error) {
	return
}

parse_language_server_command :: proc(args: []string) -> (cmd: Language_Server, err: Command_Error) {
	return
}


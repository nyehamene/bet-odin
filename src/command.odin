package main

import "base:intrinsics"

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

Command :: struct {
	err:  Command_Error,
	data: union {
		Command_Build,
		Command_Format,
		Command_LS,
		Command_Help,
		Command_Version,
	},
}

parse_commandline_args :: proc(cmd: ^Command, args: []string) {
	if len(args) == 0 {
		cmd.data = Command_Help{}
		cmd.err = .No_Command
		return
	}

	// odinfmt: disable
	switch args[0] {
	case "help":    cmd.data = Command_Help{}
	case "version": cmd.data = Command_Version{}
	case "build":   cmd.data, cmd.err = parse_build_command(args[1:])
	case "fmt":     cmd.data, cmd.err = parse_format_command(args[1:])
	case "ls":      cmd.data, cmd.err = parse_language_server_command(args[1:])
	case:           cmd.data, cmd.err = Command_Help{}, .Invalid_Command
	}
	// odinfmt: enable
}

parse_build_command :: proc(args: []string) -> (Command_Build, Command_Error) {
	cmd := Command_Build{}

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

	cmd.option = option
	return cmd, nil
}

parse_format_command :: proc(args: []string) -> (Command_Format, Command_Error) {
	cmd := Command_Format{}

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

	cmd.option = option
	return cmd, nil
}

parse_language_server_command :: proc(args: []string) -> (Command_LS, Command_Error) {
	cmd := Command_LS{}

	if len(args) == 0 {
		return cmd, nil
	}

	switch args[0] {
	case "--log":
		if len(args) < 2 {
			return cmd, .Missing_Command_Argument
		}
		cmd.log_file_path = args[1]
	case:
		return cmd, .Invalid_Command
	}

	return cmd, nil
}


package command

import "core:fmt"

parse_commandline_args :: proc(args: []string) -> (cmd: Command, ok: bool) {
	if len(args) == 0 {
		fmt.println("no command")
		return cmd, false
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
		fmt.println("invalid command:", args[0])
		return cmd, false
	}

	return cmd, true
}

parse_build_command :: proc(args: []string) -> (cmd: Build, ok: bool) {
	if len(args) == 0 {
		return cmd, false
	}

	option: Option
	switch args[0] {
	case "-f", "--file":
		if len(args) < 2 {
			return cmd, false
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
	return cmd, true
}

parse_format_command :: proc(args: []string) -> (cmd: Format, ok: bool) {
	return
}

parse_language_server_command :: proc(args: []string) -> (cmd: Language_Server, ok: bool) {
	return
}


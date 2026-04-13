package main

import "./bet"
import "core:fmt"
import "core:io"
import "core:log"
import "core:mem"
import "core:os"
import "core:strings"
import "core:testing"


VERSION :: "0.0.1"

usage_text: string : #load("./usage.txt")
build_usage_text: string : #load("./build.txt")
fmt_usage_text: string : #load("./fmt.txt")
ls_usage_text: string : #load("./ls.txt")

main :: proc() {
	when ODIN_DEBUG {
		track: mem.Tracking_Allocator
		mem.tracking_allocator_init(&track, context.allocator)
		context.allocator = mem.tracking_allocator(&track)

		defer {
			if len(track.allocation_map) > 0 {
				for _, entry in track.allocation_map {
					fmt.eprintf("%v leaked %v bytes\n", entry.location, entry.size)
				}
			}
			mem.tracking_allocator_destroy(&track)
		}
	}

	stdout := os.to_writer(os.stdout)
	defer io.destroy(stdout)

	stderr := os.to_writer(os.stderr)
	defer io.destroy(stderr)

	args := os.args[1:]
	if err := run(stdout, stderr, args); err != nil {
		os.exit(1)
	}
}

run :: proc(stdout, stderr: io.Writer, args: []string) -> Error {
	cmd: Command
	parse_commandline_args(&cmd, args)

	// odinfmt: disable
	switch data in cmd.data {
	case Command_Help:    return run_help(&cmd, data, stdout, stderr)
	case Command_Version: return run_version(&cmd, data, stdout, stderr)
	case Command_Build:   return run_build(&cmd, data, stdout, stderr)
	case Command_Format:  return run_format(&cmd, data, stdout, stderr)
	case Command_LS:      return run_ls(&cmd, data, stdout, stderr)
	}
	// odinfmt: enable

	return nil
}

run_help :: proc(cmd: ^Command, cmd_data: Command_Help, stdout, stderr: io.Writer) -> Error {
	if err := cmd.err; err != nil do switch err {
	case .None:
	case .Invalid_Command, .Missing_Command_Argument, .No_Command:
		fmt.wprintln(stderr, usage_text)
		return err
	}

	fmt.wprint(stdout, usage_text)
	return nil
}

run_version :: proc(cmd: ^Command, cmd_data: Command_Version, stdout, stderr: io.Writer) -> Error {
	if err := cmd.err; err != nil do switch err {
	case .None:
	case .Invalid_Command, .Missing_Command_Argument, .No_Command:
		fmt.wprintln(stderr, usage_text)
		return err
	}

	fmt.wprintfln(stdout, "Bet %s", VERSION)
	return nil
}

run_build :: proc(cmd: ^Command, cmd_data: Command_Build, stdout, stderr: io.Writer) -> Error {

	if err := cmd.err; err != nil do switch err {
	case .None:
	case .No_Command:
		fmt.wprintln(stderr, usage_text)
		return err
	case .Invalid_Command, .Missing_Command_Argument:
		fmt.wprintln(stderr, build_usage_text)
		return err
	}

	w: bet.Workspace
	bet.workspace_init(&w, bet.error_handler)
	defer bet.workspace_destroy_arena(&w)

	allocator := bet.ast_allocator(&w)
	loader: File_Loader
	loader_init(&loader, allocator)
	defer loader_destroy_file(&loader)

	ctx := Build_Context {
		stdout    = stdout,
		stderr    = stderr,
		workspace = &w,
		loader    = &loader,
	}

	// odinfmt: disable
	switch opt in cmd_data.option {
	case Option_Package:   build_package(&ctx, opt.path) or_return
	case Option_Workspace: build_workspace(&ctx, opt.path) or_return
	case Option_File:
		p := bet.make_workspace_package_unnamed(&w) or_return
		build_file(&ctx, p, opt.name) or_return
	}
	// odinfmt: enable

	build(&ctx) or_return
	assert(ctx.workspace != nil)
	return nil
}

run_format :: proc(cmd: ^Command, cmd_data: Command_Format, stdout, stderr: io.Writer) -> Error {

	if err := cmd.err; err != nil do switch err {
	case .None:
	case .No_Command:
		fmt.wprintln(stderr, usage_text)
		return err
	case .Invalid_Command, .Missing_Command_Argument:
		fmt.wprintln(stderr, fmt_usage_text)
		return err
	}

	ctx := &Format_Context{}

	switch opt in cmd_data.option {
	case Option_File:
		format_file(ctx, opt)
	case Option_Package:
		format_package(ctx, opt)
	case Option_Workspace:
		format_workspace(ctx, opt)
	}

	format(ctx)
	return nil
}

run_ls :: proc(cmd: ^Command, cmd_data: Command_LS, stdout, stderr: io.Writer) -> Error {

	if err := cmd.err; err != nil do switch err {
	case .None:
	case .No_Command:
		fmt.wprintln(stderr, usage_text)
		return err
	case .Invalid_Command, .Missing_Command_Argument:
		fmt.wprintln(stderr, ls_usage_text)
		return err
	}

	ctx := &Language_Server_Context{log_file_path = cmd_data.log_file_path}
	language_server_start(ctx, cmd_data)
	return nil
}

@(test)
test_run :: proc(t: ^testing.T) {
	Test_Case :: struct {
		name:            string,
		expected_stdout: string,
		expected_stderr: string,
		expect_error:    bool,
		args:            []string,
	}

	// odinfmt: disable
	test_cases := []Test_Case {
		{
			name = "version",
			args = {"version"},
			expected_stdout = "Bet " + VERSION + "\n"
		},
		{
			name = "help",
			args = {"help"},
			expected_stdout = usage_text
		},
		{
			name = "build file example/example.bet",
			args = { "build", "--file", "example/example.bet" },
		},
		{
			name = "build package example",
			args = { "build", "--package", "example/bar" },
		},
		{
			name = "build workspace example",
			args = { "build", "--work", "example/" },
		},
	}
	// odinfmt: enable

	stdout_sb := strings.builder_make_none()
	defer strings.builder_destroy(&stdout_sb)

	stderr_sb := strings.builder_make_none()
	defer strings.builder_destroy(&stderr_sb)

	for test_case in test_cases {

		defer strings.builder_reset(&stdout_sb)
		defer strings.builder_reset(&stderr_sb)

		stdout := strings.to_writer(&stdout_sb)
		stderr := strings.to_writer(&stderr_sb)

		run_err := run(stdout, stderr, test_case.args)

		if test_case.expect_error {
			testing.expect(t, run_err != nil, "build succeeded unexpectedly")
			continue
		}

		got_stdout := strings.to_string(stdout_sb)
		testing.expect_value(t, got_stdout, test_case.expected_stdout)

		got_stderr := strings.to_string(stderr_sb)
		testing.expect_value(t, got_stderr, test_case.expected_stderr)
	}
}


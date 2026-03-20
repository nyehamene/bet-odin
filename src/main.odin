package main

import "./bet"
import "core:fmt"
import "core:io"
import "core:mem"
import "core:mem/virtual"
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

run :: proc(stdout, stderr: io.Writer, args: []string) -> Build_Error {

	cmd, err := parse_commandline_args(args)

	if err == .No_Command {
		fmt.wprintln(stderr, usage_text)
		return err
	}

	// odinfmt: disable
	switch cmd_current in cmd {
	case Command_Help:    fmt.wprint(stdout, usage_text)
	case Command_Version: fmt.wprintfln(stdout, "Bet %s", VERSION)

	case Command_Build:

		switch err {
		case .None: // okay
		case .No_Command: panic("unreachable")
		case .Invalid_Command, .Missing_Command_Argument:
			fmt.wprintln(stderr, build_usage_text)
			return err
		}

		arena := virtual.Arena{}
		w := &bet.Workspace{arena = arena}
		ctx := &Build_Context{stdout = stdout, stderr = stderr, workspace = w}
		defer virtual.arena_free_all(&arena)

		switch opt in cmd_current.option {
		case Option_File:      build_file(ctx, opt) or_return
		case Option_Package:   build_package(ctx, opt) or_return
		case Option_Workspace: build_workspace(ctx, opt) or_return
		}

	case Command_Format:

		switch err {
		case .None: // okay
		case .No_Command: panic("unreachable")
		case .Invalid_Command, .Missing_Command_Argument:
			fmt.wprintln(stderr, fmt_usage_text)
			return err
		}

		ctx := &Format_Context{}

		switch opt in cmd_current.option {
		case Option_File:      format_file(ctx, opt)
		case Option_Package:   format_package(ctx, opt)
		case Option_Workspace: format_workspace(ctx, opt)
		}

	case Command_LS:

		switch err {
		case .None: // okay
		case .No_Command: panic("unreachable")
		case .Invalid_Command, .Missing_Command_Argument:
			fmt.wprintln(stderr, ls_usage_text)
			return err
		}

		ctx := &Language_Server_Context{log_file_path = cmd_current.log_file_path}
		language_server_start(ctx, cmd_current)

	case:
		switch err {
		case .None: // okay
		case .No_Command: panic("unreachable")
		case .Invalid_Command, .Missing_Command_Argument:
			fmt.wprintln(stderr, usage_text)
			return err
		}
	}
	// odinfmt: enable

	return nil
}

@(test)
run_test :: proc(t: ^testing.T) {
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
			name = "build ../example/main.bet",
			args = { "build", "--file", "example/main.bet" },
		},
	}
	// odinfmt: enable

	allocator := context.allocator
	context.allocator = context.temp_allocator

	stdout_sb := strings.builder_make_none()
	defer strings.builder_destroy(&stdout_sb)

	stderr_sb := strings.builder_make_none()
	defer strings.builder_destroy(&stderr_sb)

	for test_case in test_cases {

		defer free_all(allocator)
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


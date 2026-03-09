package main

import "core:fmt"
import "core:io"
import "core:log"
import "core:mem"
import "core:os"
import "core:strings"
import "core:testing"

import "./command"

VERSION :: "0.0.1"

usage_text: string : #load("usage.txt")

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

		// XXX: is there any value in tracking allocation on the temp allocator
		track_temp: mem.Tracking_Allocator
		mem.tracking_allocator_init(&track_temp, context.temp_allocator)
		context.temp_allocator = mem.tracking_allocator(&track_temp)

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
		fmt.printfln("%s", err)
		os.exit(1)
	}
}

run :: proc(stdout, stderr: io.Writer, args: []string) -> Error {

	arg := command.parse_commandline_args(args) or_return

	switch cmd in arg {
	case command.Help:
		fmt.wprint(stdout, usage_text)

	case command.Version:
		fmt.wprintfln(stdout, "Bet %s", VERSION)

	case command.Build:
		switch opt in cmd.option {
		case command.Option_File:
			build_file(stdout, stderr, opt) or_return

		case command.Option_Package:
			build_package(stdout, stderr, opt) or_return

		case command.Option_Workspace:
			build_workspace(stdout, stderr, opt) or_return
		}

	case command.Format:
		switch opt in cmd.option {
		case command.Option_File:
			fmt.wprintfln(stdout, "format file: %s", opt.name)
		case command.Option_Package:
			fmt.wprintfln(stdout, "format package: %s", opt.path)
		case command.Option_Workspace:
			fmt.wprintfln(stdout, "format workspace: %s", opt.path)
		}

	case command.Language_Server:

	}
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

	for test_case in test_cases {

		defer free_all(allocator)

		stdout_sb := strings.builder_make_none()
		defer strings.builder_destroy(&stdout_sb)

		stderr_sb := strings.builder_make_none()
		defer strings.builder_destroy(&stderr_sb)

		stdout := strings.to_writer(&stdout_sb)
		stderr := strings.to_writer(&stderr_sb)

		args := test_case.args

		run_err := run(stdout, stderr, args)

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


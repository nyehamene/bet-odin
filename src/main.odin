package main

import "core:fmt"
import "core:io"
import "core:log"
import "core:mem"
import "core:os"
import "core:strings"
import "core:testing"

import "src:command"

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
	stderr := os.to_writer(os.stderr)
	args := os.args[1:]

	logger := create_logger("bet.log")

	if ok := run(stdout, stderr, args, logger); !ok {
		os.exit(1)
	}
}

// create_logger returns a file logger name log_filename. It returns a console logger
// if the log file could not be created/opened.
create_logger :: proc(log_filename: string, temp: bool = false) -> log.Logger {

	temp_logger: if temp {
		log_file_dir := os.temp_directory(context.temp_allocator) or_break temp_logger
		log_file := os.create_temp_file(log_file_dir, log_filename, {.Write, .Create}) or_break temp_logger
		logger := log.create_file_logger(log_file)
		return logger
	}

	log_file, err := os.open(log_filename, {.Write, .Create})
	if err != nil {
		fmt.println("failed create log file. Using console logger instead.")
		logger := log.create_console_logger()
		return logger
	}

	logger := log.create_file_logger(log_file)
	return logger
}

run :: proc(stdout, stderr: io.Writer, args: []string, logger: log.Logger) -> bool {

	arg, args_ok := command.parse_commandline_args(args)
	if !args_ok {
		io.write_string(stderr, usage_text)
		return false
	}

	switch cmd in arg {
	case command.Help:
		fmt.wprint(stdout, usage_text)

	case command.Version:
		fmt.wprintfln(stdout, "Bet %s", VERSION)

	case command.Build:
		switch opt in cmd.option {
		case command.Option_File:
			fmt.wprintfln(stdout, "build file: %s", opt.name)
		case command.Option_Package:
			fmt.wprintfln(stdout, "build package: %s", opt.path)
		case command.Option_Workspace:
			fmt.wprintfln(stdout, "build workspace: %s", opt.path)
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
	return false
}

@(test)
run_test :: proc(t: ^testing.T) {
	Test_Case :: struct {
		name:       string,
		expected:   string,
		want_error: bool,
		args:       []string,
	}

	test_cases := []Test_Case {
		{name = "version", args = []string{"version"}, expected = "Bet " + VERSION + "\n"},
		{name = "help", args = []string{"help"}, expected = usage_text},
	}

	allocator := context.allocator
	context.allocator = context.temp_allocator

	logger := create_logger("bet-test.log", temp = true)

	for test_case in test_cases {

		defer free_all(allocator)

		stdout_sb := strings.builder_make_none()
		defer strings.builder_destroy(&stdout_sb)

		stderr_sb := strings.builder_make_none()
		defer strings.builder_destroy(&stderr_sb)

		stdout := strings.to_writer(&stdout_sb)
		stderr := strings.to_writer(&stderr_sb)

		args := test_case.args

		run_ok := run(stdout, stderr, args, logger)

		if test_case.want_error {
			testing.expect_value(t, run_ok, false)
			continue
		}

		got := strings.to_string(stdout_sb)
		testing.expect_value(t, test_case.expected, got)
	}
}


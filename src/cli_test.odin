package main

import "core:strings"
import "core:testing"

@(private)
expect_stderr :: proc(t: ^testing.T, sb: ^strings.Builder, expected: string) {
	got := strings.trim_space(strings.to_string(sb^))
	testing.expect_value(t, got, strings.trim_space(expected))
}

@(private)
expect_stderr_usage :: proc(t: ^testing.T, sb: ^strings.Builder) {
	expect_stderr(t, sb, usage_text)
}

@(test)
test_parse_command_help :: proc(t: ^testing.T) {
	cmd, err := parse_commandline_args({"help"})
	testing.expect(t, err == nil, "expected no error")
	testing.expect_value(t, cmd, Command_Help{})
}

@(test)
test_parse_command_version :: proc(t: ^testing.T) {
	cmd, err := parse_commandline_args({"version"})
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd, Command_Version{})
}

@(test)
test_parse_command_invalid :: proc(t: ^testing.T) {
	_, err := parse_commandline_args({"invalid"})
	testing.expect_value(t, err, Command_Error.Invalid_Command)
}

@(test)
test_parse_command_empty :: proc(t: ^testing.T) {
	_, err := parse_commandline_args({})
	testing.expect_value(t, err, Command_Error.No_Command)
}

@(test)
test_parse_build_file :: proc(t: ^testing.T) {
	cmd, err := parse_commandline_args({"build", "-f", "foo.bet"})
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.(Command_Build).option.(Option_File).name, "foo.bet")
}

@(test)
test_parse_build_file_long :: proc(t: ^testing.T) {
	cmd, err := parse_commandline_args({"build", "--file", "foo.bet"})
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.(Command_Build).option.(Option_File).name, "foo.bet")
}

@(test)
test_parse_build_package :: proc(t: ^testing.T) {
	cmd, err := parse_commandline_args({"build", "-p", "mypkg"})
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.(Command_Build).option.(Option_Package).path, "mypkg")
}

@(test)
test_parse_build_package_default :: proc(t: ^testing.T) {
	cmd, err := parse_commandline_args({"build", "-p"})
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.(Command_Build).option.(Option_Package).path, ".")
}

@(test)
test_parse_build_workspace :: proc(t: ^testing.T) {
	cmd, err := parse_commandline_args({"build", "-w", "myws"})
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.(Command_Build).option.(Option_Workspace).path, "myws")
}

@(test)
test_parse_build_missing_arg :: proc(t: ^testing.T) {
	_, err := parse_commandline_args({"build"})
	testing.expect_value(t, err, Command_Error.Missing_Command_Argument)
}

@(test)
test_parse_fmt_file :: proc(t: ^testing.T) {
	cmd, err := parse_commandline_args({"fmt", "-f", "foo.bet"})
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.(Command_Format).option.(Option_File).name, "foo.bet")
}

@(test)
test_parse_fmt_package :: proc(t: ^testing.T) {
	cmd, err := parse_commandline_args({"fmt", "-p", "mypkg"})
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.(Command_Format).option.(Option_Package).path, "mypkg")
}

@(test)
test_parse_fmt_workspace :: proc(t: ^testing.T) {
	cmd, err := parse_commandline_args({"fmt", "-w", "myws"})
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.(Command_Format).option.(Option_Workspace).path, "myws")
}

@(test)
test_parse_fmt_missing_arg :: proc(t: ^testing.T) {
	_, err := parse_commandline_args({"fmt"})
	testing.expect_value(t, err, Command_Error.Missing_Command_Argument)
}

@(test)
test_parse_ls :: proc(t: ^testing.T) {
	cmd, err := parse_commandline_args({"ls"})
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.(Command_LS).log_file_path, "")
}

@(test)
test_parse_ls_log :: proc(t: ^testing.T) {
	cmd, err := parse_commandline_args({"ls", "--log", "debug.log"})
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.(Command_LS).log_file_path, "debug.log")
}

@(test)
test_run_version :: proc(t: ^testing.T) {
	sb := strings.builder_make_none()
	defer strings.builder_destroy(&sb)
	w := strings.to_writer(&sb)

	err := run(w, w, {"version"})
	testing.expect(t, err == nil)
	testing.expect(
		t,
		strings.contains(strings.to_string(sb), "Bet " + VERSION),
		"expected version output",
	)
}

@(test)
test_run_help :: proc(t: ^testing.T) {
	sb := strings.builder_make_none()
	defer strings.builder_destroy(&sb)
	w := strings.to_writer(&sb)

	err := run(w, w, {"help"})
	testing.expect(t, err == nil)
	testing.expect_value(t, strings.to_string(sb), usage_text)
}

@(test)
test_run_no_command :: proc(t: ^testing.T) {
	stdout_sb, stderr_sb: strings.Builder

	stdout_sb = strings.builder_make_none()
	defer strings.builder_destroy(&stdout_sb)

	stderr_sb = strings.builder_make_none()
	defer strings.builder_destroy(&stderr_sb)

	stdout := strings.to_writer(&stdout_sb)
	stderr := strings.to_writer(&stderr_sb)

	err_run := run(stdout, stderr, []string{})
	testing.expect_value(t, err_run, Command_Error.No_Command)
	testing.expect_value(t, strings.to_string(stdout_sb), "")
	expect_stderr_usage(t, &stderr_sb)
}

@(test)
test_run_invalid_command :: proc(t: ^testing.T) {
	stdout_sb, stderr_sb: strings.Builder

	stdout_sb = strings.builder_make_none()
	defer strings.builder_destroy(&stdout_sb)

	stderr_sb = strings.builder_make_none()
	defer strings.builder_destroy(&stderr_sb)

	stdout := strings.to_writer(&stdout_sb)
	stderr := strings.to_writer(&stderr_sb)

	err_run := run(stdout, stderr, {"foo"})
	testing.expect(t, err_run == Command_Error.Invalid_Command)
	testing.expect_value(t, strings.to_string(stdout_sb), "")
	expect_stderr_usage(t, &stderr_sb)
}

@(test)
test_run_build_missing_arg :: proc(t: ^testing.T) {
	stdout_sb, stderr_sb: strings.Builder

	stdout_sb = strings.builder_make_none()
	defer strings.builder_destroy(&stdout_sb)

	stderr_sb = strings.builder_make_none()
	defer strings.builder_destroy(&stderr_sb)

	stdout := strings.to_writer(&stdout_sb)
	stderr := strings.to_writer(&stderr_sb)

	err_run := run(stdout, stderr, {"build"})
	testing.expect_value(t, err_run, Command_Error.Missing_Command_Argument)
	expect_stderr(t, &stderr_sb, build_usage_text)
}

@(test)
test_run_fmt_missing_arg :: proc(t: ^testing.T) {
	stdout_sb, stderr_sb: strings.Builder

	stdout_sb = strings.builder_make_none()
	defer strings.builder_destroy(&stdout_sb)

	stderr_sb = strings.builder_make_none()
	defer strings.builder_destroy(&stderr_sb)

	stdout := strings.to_writer(&stdout_sb)
	stderr := strings.to_writer(&stderr_sb)

	err_run := run(stdout, stderr, {"fmt"})
	testing.expect_value(t, err_run, Command_Error.Missing_Command_Argument)
	expect_stderr(t, &stderr_sb, fmt_usage_text)
}

@(test)
test_run_ls_invalid_arg :: proc(t: ^testing.T) {
	stdout_sb, stderr_sb: strings.Builder

	stdout_sb = strings.builder_make_none()
	defer strings.builder_destroy(&stdout_sb)

	stderr_sb = strings.builder_make_none()
	defer strings.builder_destroy(&stderr_sb)

	stdout := strings.to_writer(&stdout_sb)
	stderr := strings.to_writer(&stderr_sb)

	err_run := run(stdout, stderr, {"ls", "--invalid"})
	testing.expect_value(t, err_run, Command_Error.Invalid_Command)
	expect_stderr(t, &stderr_sb, ls_usage_text)
}



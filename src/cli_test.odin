package main

import "core:io"
import "core:strings"
import "core:testing"

import "./bet"


@(private = "file")
create_test_context :: proc(stdout, stderr: io.Writer) -> (^Build_Context, ^bet.Workspace) {
	w := new(bet.Workspace)
	bet.workspace_init(w, bet.error_handler)
	ctx := new(Build_Context)
	ctx^ = Build_Context {
		stdout    = stdout,
		stderr    = stderr,
		workspace = w,
	}
	return ctx, w
}

@(private = "file")
expect_stderr :: proc(t: ^testing.T, sb: ^strings.Builder, expected: string) {
	got := strings.trim_space(strings.to_string(sb^))
	testing.expect_value(t, strings.trim_space(got), strings.trim_space(expected))
}

@(private)
expect_stderr_usage :: proc(t: ^testing.T, sb: ^strings.Builder) {
	expect_stderr(t, sb, usage_text)
}

@(test)
test_parse_command_help :: proc(t: ^testing.T) {
	cmd := Command{}
	parse_commandline_args(&cmd, {"help"})
	err := cmd.err
	testing.expect(t, err == nil, "expected no error")
	testing.expect_value(t, cmd.data, Command_Help{})
}

@(test)
test_parse_command_version :: proc(t: ^testing.T) {
	cmd := Command{}
	parse_commandline_args(&cmd, {"version"})
	err := cmd.err
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.data, Command_Version{})
}

@(test)
test_parse_command_invalid :: proc(t: ^testing.T) {
	cmd := Command{}
	parse_commandline_args(&cmd, {"invalid"})
	err := cmd.err
	testing.expect_value(t, err, Command_Error.Invalid_Command)
}

@(test)
test_parse_command_empty :: proc(t: ^testing.T) {
	cmd := Command{}
	parse_commandline_args(&cmd, {})
	err := cmd.err
	testing.expect_value(t, err, Command_Error.No_Command)
}

@(test)
test_parse_build_file :: proc(t: ^testing.T) {
	cmd := Command{}
	parse_commandline_args(&cmd, {"build", "-f", "foo.bet"})
	err := cmd.err
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.data.(Command_Build).option.(Option_File).name, "foo.bet")
}

@(test)
test_parse_build_file_long :: proc(t: ^testing.T) {
	cmd := Command{}
	parse_commandline_args(&cmd, {"build", "--file", "foo.bet"})
	err := cmd.err
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.data.(Command_Build).option.(Option_File).name, "foo.bet")
}

@(test)
test_parse_build_package :: proc(t: ^testing.T) {
	cmd := Command{}
	parse_commandline_args(&cmd, {"build", "-p", "mypkg"})
	err := cmd.err
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.data.(Command_Build).option.(Option_Package).path, "mypkg")
}

@(test)
test_parse_build_package_default :: proc(t: ^testing.T) {
	cmd := Command{}
	parse_commandline_args(&cmd, {"build", "-p"})
	err := cmd.err
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.data.(Command_Build).option.(Option_Package).path, ".")
}

@(test)
test_parse_build_workspace :: proc(t: ^testing.T) {
	cmd := Command{}
	parse_commandline_args(&cmd, {"build", "-w", "myws"})
	err := cmd.err
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.data.(Command_Build).option.(Option_Workspace).path, "myws")
}

@(test)
test_parse_build_missing_arg :: proc(t: ^testing.T) {
	cmd := Command{}
	parse_commandline_args(&cmd, {"build"})
	err := cmd.err
	testing.expect_value(t, err, Command_Error.Missing_Command_Argument)
}

@(test)
test_parse_fmt_file :: proc(t: ^testing.T) {
	cmd := Command{}
	parse_commandline_args(&cmd, {"fmt", "-f", "foo.bet"})
	err := cmd.err
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.data.(Command_Format).option.(Option_File).name, "foo.bet")
}

@(test)
test_parse_fmt_package :: proc(t: ^testing.T) {
	cmd := Command{}
	parse_commandline_args(&cmd, {"fmt", "-p", "mypkg"})
	err := cmd.err
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.data.(Command_Format).option.(Option_Package).path, "mypkg")
}

@(test)
test_parse_fmt_workspace :: proc(t: ^testing.T) {
	cmd := Command{}
	parse_commandline_args(&cmd, {"fmt", "-w", "myws"})
	err := cmd.err
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.data.(Command_Format).option.(Option_Workspace).path, "myws")
}

@(test)
test_parse_fmt_missing_arg :: proc(t: ^testing.T) {
	cmd := Command{}
	parse_commandline_args(&cmd, {"fmt"})
	err := cmd.err
	testing.expect_value(t, err, Command_Error.Missing_Command_Argument)
}

@(test)
test_parse_ls :: proc(t: ^testing.T) {
	cmd := Command{}
	parse_commandline_args(&cmd, {"ls"})
	err := cmd.err
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.data.(Command_LS).log_file_path, "")
}

@(test)
test_parse_ls_log :: proc(t: ^testing.T) {
	cmd := Command{}
	parse_commandline_args(&cmd, {"ls", "--log", "debug.log"})
	err := cmd.err
	testing.expect(t, err == nil)
	testing.expect_value(t, cmd.data.(Command_LS).log_file_path, "debug.log")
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

	ctx, work := create_test_context(stdout, stderr)
	defer free(ctx)
	defer free(work)

	err_run := run(stdout, stderr, []string{})

	switch err_run {
	case Command_Error.No_Command:
	// expected
	case:
		testing.expect_value(t, err_run, Command_Error.No_Command)
	}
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

	ctx, work := create_test_context(stdout, stderr)
	defer free(ctx)
	defer free(work)

	err_run := run(stdout, stderr, {"foo"})

	switch err_run {
	case Command_Error.Invalid_Command:
	// expected
	case:
		testing.expect_value(t, err_run, Command_Error.Invalid_Command)
	}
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

	ctx, work := create_test_context(stdout, stderr)
	defer free(ctx)
	defer free(work)

	err_run := run(stdout, stderr, {"build"})

	switch err_run {
	case Command_Error.Missing_Command_Argument:
	// expected
	case:
		testing.expect_value(t, err_run, Command_Error.Missing_Command_Argument)
	}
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

	ctx, work := create_test_context(stdout, stderr)
	defer free(ctx)
	defer free(work)

	err_run := run(stdout, stderr, {"fmt"})

	switch err_run {
	case Command_Error.Missing_Command_Argument:
	// expected
	case:
		testing.expect_value(t, err_run, Command_Error.Missing_Command_Argument)
	}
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

	ctx, work := create_test_context(stdout, stderr)
	defer free(ctx)
	defer free(work)

	err_run := run(stdout, stderr, {"ls", "--invalid"})

	switch err_run {
	case Command_Error.Invalid_Command:
	// expected
	case:
		testing.expect_value(t, err_run, Command_Error.Invalid_Command)
	}
	expect_stderr(t, &stderr_sb, ls_usage_text)
}


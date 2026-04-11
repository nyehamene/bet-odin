package main

import "core:io"
import "core:log"
import "core:mem/virtual"
import "core:strings"
import "core:testing"

import "./bet"

@(test)
test_build_file :: proc(t: ^testing.T) {
	workspace: bet.Workspace
	bet.workspace_init(&workspace, bet.error_handler)
	defer virtual.arena_free_all(&workspace.arena)

	out_sb := strings.builder_make_none()
	defer strings.builder_destroy(&out_sb)

	err_sb := strings.builder_make_none()
	defer strings.builder_destroy(&err_sb)

	stdout := strings.to_writer(&out_sb)
	stderr := strings.to_writer(&err_sb)

	ctx := Build_Context {
		stdout    = stdout,
		stderr    = stderr,
		workspace = &workspace,
	}

	p: bet.Package
	bet.package_init(&p, &workspace)

	err := build_file(&ctx, &p, "example/example.bet")

	if err != nil {
		log.debug("Output:", strings.to_string(out_sb), sep = "\n")
		log.debug("Build error:", strings.to_string(err_sb), sep = "\n")
		log.debug(err)
	}

	testing.expect_value(t, err, nil)
}

@(test)
test_build_package :: proc(t: ^testing.T) {
	workspace: bet.Workspace
	bet.workspace_init(&workspace, bet.error_handler)
	defer virtual.arena_free_all(&workspace.arena)

	out_sb := strings.builder_make_none()
	defer strings.builder_destroy(&out_sb)

	err_sb := strings.builder_make_none()
	defer strings.builder_destroy(&err_sb)

	stdout := strings.to_writer(&out_sb)
	stderr := strings.to_writer(&err_sb)

	ctx := Build_Context {
		stdout    = stdout,
		stderr    = stderr,
		workspace = &workspace,
	}

	err := build_package(&ctx, "example/bar")

	if err != nil {
		log.debug("Output:", strings.to_string(out_sb), sep = "\n")
		log.debug("Build error:", strings.to_string(err_sb), sep = "\n")
		log.debug(err)
	}

	testing.expect_value(t, err, nil)
	testing.expect_value(t, len(workspace.modules), 3)
	testing.expect_value(t, len(workspace.packages), 1)
	testing.expect_value(t, len(workspace.packages[0].modules), 3)

	descriptor, descriptor_ok := workspace.packages[0].descriptor.?

	testing.expect_value(t, descriptor_ok, true)
	testing.expect_value(t, descriptor.name, "bet.package")
	testing.expect_value(t, descriptor.error_count, 0)
}

@(test)
test_build_workspace :: proc(t: ^testing.T) {
	workspace: bet.Workspace
	bet.workspace_init(&workspace, bet.error_handler)
	defer virtual.arena_free_all(&workspace.arena)

	out_sb := strings.builder_make_none()
	defer strings.builder_destroy(&out_sb)

	err_sb := strings.builder_make_none()
	defer strings.builder_destroy(&err_sb)

	stdout := strings.to_writer(&out_sb)
	stderr := strings.to_writer(&err_sb)

	ctx := Build_Context {
		stdout    = stdout,
		stderr    = stderr,
		workspace = &workspace,
	}

	err := build_workspace(&ctx, "example/")

	if err != nil {
		log.debug("Output:", strings.to_string(out_sb), sep = "\n")
		log.debug("Build error:", strings.to_string(err_sb), sep = "\n")
		log.debug(err)
	}

	testing.expect_value(t, err, nil)
	testing.expect_value(t, len(workspace.packages), 3)

	testing.expect_value(t, workspace.packages[0].path, "example/foo")
	testing.expect_value(t, len(workspace.packages[0].modules), 2)
	pkg_foo_desc, pkg_foo_has_desc := workspace.packages[0].descriptor.?
	testing.expect_value(t, pkg_foo_has_desc, true)

	testing.expect_value(t, workspace.packages[1].path, "example/bar")
	testing.expect_value(t, len(workspace.packages[1].modules), 3)
	pkg_bar_desc, pkg_bar_has_desc := workspace.packages[1].descriptor.?
	testing.expect_value(t, pkg_bar_has_desc, true)

	testing.expect_value(t, workspace.packages[2].path, "example")
	testing.expect_value(t, len(workspace.packages[2].modules), 1)
	pkg_example_desc, pkg_example_has_desc := workspace.packages[2].descriptor.?
	testing.expect_value(t, pkg_example_has_desc, false)
}


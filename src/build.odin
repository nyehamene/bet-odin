package main

import "base:runtime"
import "core:io"
import "core:log"
import "core:os"
import "core:path/filepath"
import "core:strings"

import "./bet"

Build_Context :: struct {
	stderr, stdout: io.Writer,
	workspace:      ^bet.Workspace,
}

build_file :: proc(
	ctx: ^Build_Context,
	p: ^bet.Package,
	filename: string,
	loc := #caller_location,
) -> Error {

	assert(ctx != nil)
	assert(p != nil)
	assert(filename != "")

	w := ctx.workspace
	assert(w != nil)

	module, err := bet.make_workspace_module(w, p, filename, ctx.stdout, ctx.stderr, loc)

	if module.name == "bet.package" {
		module.kind = .Descriptor_Package
		p.descriptor = module
	}

	return nil if err == nil else err
}

build_package :: proc(ctx: ^Build_Context, path: string, loc := #caller_location) -> Error {
	assert(ctx != nil)
	assert(path != "")
	assert(ctx.workspace != nil)

	err: Error
	p := bet.make_workspace_package(ctx.workspace, path) or_return

	files := os.read_directory_by_path(path, 0, context.temp_allocator) or_return
	defer free_all(context.temp_allocator)

	allocator := bet.ast_allocator(ctx.workspace)
	for file in files {

		if file.type != .Regular do continue
		if !strings.ends_with(file.name, ".bet") && file.name != "bet.package" {
			continue
		}

		file_path := strings.clone(file.fullpath, allocator)
		err_build := build_file(ctx, p, file_path, loc)
		if err_build != nil do if err == nil do err = err_build
	}

	return nil if err == nil else err
}

build_workspace :: proc(ctx: ^Build_Context, path: string, loc := #caller_location) -> Error {
	assert(ctx != nil)
	assert(path != "")
	assert(ctx.workspace != nil)

	work := ctx.workspace
	work_path := filepath.join({path, "bet.work"}, context.temp_allocator) or_return
	work_data := os.read_entire_file_from_path(work_path, context.temp_allocator, loc) or_return

	allocator := bet.ast_allocator(work)

	pkg := new(bet.Package, allocator, loc)
	bet.package_init(pkg, work)

	work_module, err_mod := bet.make_workspace_module(work, pkg, work_path, ctx.stdout, ctx.stderr)
	work_module.kind = .Descriptor_Workspace
	work.descriptor = work_module

	assert(pkg.workspace != nil)

	if err_mod != nil {
		return err_mod
	}

	p: bet.Parser
	bet.parser_init(&p, work_module, string(work_data)) or_return
	bet.parse_work(&p, work_module)

	err: Error

	for include_path in work_module.workspace.include_paths {
		log.debug(path, include_path)

		pkg_path, err_path := filepath.join({path, include_path}, bet.ast_allocator(work))

		if err_path != nil {
			log.debug("path error", err_path)
			continue
		}

		err_pkg := build_package(ctx, pkg_path, loc)
		if err_pkg != nil do if err == nil do err = err_pkg
	}

	return nil if err == nil else err
}

build :: proc(ctx: ^Build_Context, loc := #caller_location) -> Error {
	assert(ctx != nil)
	assert(ctx.workspace != nil)

	err: Error

	for module in ctx.workspace.modules {
		assert(module.pkg != nil)
		module_err := build_module(ctx, module, loc)
		if module_err != nil do if err == nil do err = module_err
	}

	return nil if err == nil else err
}

@(require_results)
build_module :: proc(ctx: ^Build_Context, module: ^bet.Module, loc := #caller_location) -> Error {
	assert(ctx != nil)
	assert(ctx.workspace != nil)
	assert(module != nil)
	assert(module.pkg != nil)

	filename := module.filename
	data := os.read_entire_file_from_path(filename, context.temp_allocator, loc) or_return
	defer free_all(context.temp_allocator)

	p: bet.Parser
	bet.parser_init(&p, module, string(data)) or_return
	ok := bet.parse_module(&p, module)

	if !ok {
		log.debugf("%s errors in module %s: %d", module.pkg.name, module.name, module.error_count)
		return Build_Error.Parser_Error
	}

	return nil
}


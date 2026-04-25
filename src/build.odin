package main

import "base:runtime"
import "core:io"
import "core:log"
import "core:os"
import "core:path/filepath"

import "./bet"

Build_Context :: struct {
	stderr, stdout: io.Writer,
	loader:         ^Loader,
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

	work := ctx.workspace
	assert(work != nil)

	module, err := bet.make_workspace_module(work, p, filename, ctx.stdout, ctx.stderr, loc)

	if module.name == "bet.package" {
		module.kind = .Descriptor_Package
		p.descriptor = module
	}

	return nil if err == nil else err
}

build_package :: proc(ctx: ^Build_Context, path: string, loc := #caller_location) -> Error {
	assert(ctx != nil)
	assert(path != "")

	loader := ctx.loader
	assert(loader != nil)

	work := ctx.workspace
	assert(work != nil)

	paths := loader->list(path)
	p := bet.make_workspace_package(work, path) or_return
	err: Error

	for mod_path in paths {
		err_b := build_file(ctx, p, mod_path, loc)
		// return last error
		if err_b != nil do if err == nil do err = err_b
	}

	return nil if err == nil else err
}

build_workspace :: proc(ctx: ^Build_Context, path: string, loc := #caller_location) -> Error {
	assert(ctx != nil)
	assert(path != "")

	loader := ctx.loader
	assert(loader != nil)

	work := ctx.workspace
	assert(work != nil)

	work_path := filepath.join({path, "bet.work"}, context.temp_allocator) or_return
	defer free_all(context.temp_allocator)

	work_data, ok := loader->load(work_path)
	if !ok do return .Loader_Error

	allocator := bet.ast_allocator(work)
	pkg := new(bet.Package, allocator, loc)
	bet.package_init(pkg, work)
	assert(pkg.workspace == work)

	work_module, err_mod := bet.make_workspace_module(work, pkg, work_path, ctx.stdout, ctx.stderr)
	work_module.kind = .Descriptor_Workspace
	work.descriptor = work_module

	if err_mod != nil do return err_mod

	err: Error
	p: bet.Parser
	bet.parser_init(&p, work_module, string(work_data)) or_return
	bet.parse_work(&p, work_module)

	for incl in work_module.includes {
		incl_path := bet.get_path_from_string(incl.path)
		pkg_path, err_path := filepath.join({path, incl_path}, bet.ast_allocator(work))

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

	work := ctx.workspace
	assert(work != nil)

	err: Error

	for module in work.modules {
		assert(module.pkg != nil)
		module_err := build_module(ctx, module, loc)
		if module_err != nil do if err == nil do err = module_err
	}

	return nil if err == nil else err
}

@(require_results)
build_module :: proc(ctx: ^Build_Context, module: ^bet.Module, loc := #caller_location) -> Error {
	assert(ctx != nil)
	assert(module != nil)

	work := ctx.workspace
	assert(work != nil)

	pkg := module.pkg
	assert(pkg != nil)

	loader := ctx.loader
	assert(loader != nil)

	filename := module.filename
	assert(filename != "")

	data, ok := loader->load(filename)
	if !ok do return .Loader_Error

	p: bet.Parser
	bet.parser_init(&p, module, data) or_return
	ok = bet.parse_module(&p, module)
	if !ok do return .Parser_Error

	return nil
}


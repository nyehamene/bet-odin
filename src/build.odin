package main

import "base:runtime"
import "core:fmt"
import "core:io"
import "core:log"
import "core:mem/virtual"
import "core:os"
import "core:path/filepath"

import "./bet"

Build_Context :: struct {
	stdout, stderr: io.Writer,
	workspace:      ^bet.Workspace,
}

Build_Error :: union #shared_nil {
	Command_Error,
	bet.Error,
	os.Error,
}

build_file :: proc(
	ctx: ^Build_Context,
	opt: Option_File,
	allocator := context.allocator,
	loc := #caller_location,
) -> Build_Error {

	assert(ctx != nil)
	assert(opt.name != "")

	workspace := ctx.workspace
	module := bet.make_workspace_module(workspace, opt.name, allocator, loc) or_return
	p := bet.make_workspace_package_unnamed(workspace, allocator, loc) or_return

	append(&workspace.packages, p)
	append(&p.modules, module)
	return build(ctx)
}

build_package :: proc(ctx: ^Build_Context, opt: Option_Package) -> Build_Error {
	log.debug("build package: %s", opt.path)
	return nil
}

build_workspace :: proc(ctx: ^Build_Context, opt: Option_Workspace) -> Build_Error {
	log.debug("build workspace: %s", opt.path)
	return nil
}

build :: proc(ctx: ^Build_Context) -> (err: Build_Error) {
	assert(ctx != nil)
	assert(ctx.workspace != nil)

	for pkg in ctx.workspace.packages {

		log.debugf("building package: %q", pkg.filename)

		for module in pkg.modules {

			log.debugf("building module: %q", module.filename)

			module_err := build_module(ctx, module)
			if module_err != nil {
				err = module_err
			}
		}
	}

	return err
}

@(require_results)
build_module :: proc(ctx: ^Build_Context, module: ^bet.Module) -> Build_Error {

	assert(ctx != nil)
	assert(ctx.workspace != nil)
	assert(module != nil)

	filename := module.filename
	data := os.read_entire_file_from_path(filename, context.temp_allocator) or_return
	defer free_all(context.temp_allocator)

	p: bet.Parser
	bet.parser_init(&p, string(data), filename, error_handler)
	bet.parse_module(&p, ctx.workspace, module)

	return nil
}

error_handler :: proc(filename: string, pos: bet.Pos, format: string, args: ..any) {
	fmt.printf("%s (%d/%s) ", filename, pos.line, pos.column)
	fmt.printfln(format, args)
}


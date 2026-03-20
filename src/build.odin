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

Error :: union #shared_nil {
	Command_Error,
	bet.Error,
	runtime.Allocator_Error,
	os.Error,
}

get_qualified_name :: proc(
	name: string,
	allocator := context.allocator,
) -> (
	qn: string,
	err: Error,
) {
	dir := filepath.dir(name)
	simple_name := filepath.short_stem(name)
	package_name_slashed := filepath.join({dir, simple_name}, allocator) or_return
	qn, err = filepath.replace_path_separators(package_name_slashed, '.', allocator)
	return qn, err
}

build_file :: proc(b: ^Build_Context, opt: Option_File) -> Error {

	assert(b != nil)

	allocator := virtual.arena_allocator(&b.workspace.arena)

	qmn := get_qualified_name(opt.name, context.temp_allocator) or_return
	mod := &bet.Module{name = qmn, filename = opt.name}
	mods := make_dynamic_array_len_cap([dynamic]^bet.Module, 0, 1, allocator)
	// defer delete_dynamic_array(mods) // NO OP

	append(&mods, mod)

	// implicit package
	qpn := get_qualified_name(filepath.dir(opt.name)) or_return
	pkg := &bet.Package{name = qpn, modules = mods}

	// implicit workspace
	pkgs := make_dynamic_array_len_cap([dynamic]^bet.Package, 0, 1, allocator)
	// defer delete_dynamic_array(pkgs) // NO OP

	append(&pkgs, pkg)

	bet.workspace_init(b.workspace, pkgs)
	return build(b)
}

build_package :: proc(b: ^Build_Context, opt: Option_Package) -> Error {
	log.debug("build package: %s", opt.path)
	return nil
}

build_workspace :: proc(b: ^Build_Context, opt: Option_Workspace) -> Error {
	log.debug("build workspace: %s", opt.path)
	return nil
}

build :: proc(b: ^Build_Context) -> Error {

	assert(b != nil)
	assert(b.workspace != nil)

	for pkg in b.workspace.packages {
		assert(pkg != nil, "package is nil")

		log.debugf("building package: %s", pkg.name)

		for mod in pkg.modules {
			assert(mod != nil, "module is nil")

			log.debugf("building module: %s", mod.name)

			build_module(b, mod) or_return
		}
	}

	return nil
}

build_module :: proc(b: ^Build_Context, module: ^bet.Module) -> Error {

	assert(b != nil)
	assert(b.workspace != nil)
	assert(module != nil)

	allocator := virtual.arena_allocator(&b.workspace.arena)

	p: bet.Parser
	bet.parser_init(&p, module.filename, error_handler, allocator)
	bet.parse(&p, module)

	return nil
}

error_handler :: proc(filename: string, pos: bet.Pos, format: string, args: ..any) {
	fmt.printf("%s (%d/%s) ", filename, pos.line, pos.column)
	fmt.printfln(format, args)
}


package main

import "core:mem/virtual"
import "base:runtime"
import "core:fmt"
import "core:io"
import "core:log"
import "core:mem"
import "core:os"
import "core:path/filepath"

import "./command"
import "./compiler"

Build :: struct {
	stdout, stderr: io.Writer,
	workspace:      ^Workspace,
}

Workspace :: struct {
	version:  string,
	packages: [dynamic]^Package,
}

Package :: struct {
	name:    string,
	modules: [dynamic]^Module,
}

Module :: struct {
	name:     string,
	filename: string,
}

Error :: union #shared_nil {
	runtime.Allocator_Error,
	os.Error,
	command.Error,
	compiler.Error,
}

get_qualified_name :: proc(
	name: string,
	allocator: mem.Allocator = context.allocator,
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

build_file :: proc(
	stdout, stderr: io.Writer,
	opt: command.Option_File,
	allocator: mem.Allocator = context.allocator,
) -> Error {

	qmn := get_qualified_name(opt.name) or_return
	mod := &Module{name = qmn, filename = opt.name}
	mods := make_dynamic_array_len_cap([dynamic]^Module, 0, 1)
	defer delete_dynamic_array(mods)

	append(&mods, mod)

	// implicitly package
	qpn := get_qualified_name(filepath.dir(opt.name)) or_return
	pkg := &Package{name = qpn, modules = mods}

	// implicitly workspace
	pkgs := make_dynamic_array_len_cap([dynamic]^Package, 0, 1)
	defer delete_dynamic_array(pkgs)

	append(&pkgs, pkg)

	work := Workspace {
		packages = pkgs,
	}

	b := &Build{stdout = stdout, stderr = stderr, workspace = &work}
	return build(b, allocator)
}

build_package :: proc(
	stdout, stderr: io.Writer,
	opt: command.Option_Package,
	allocator: mem.Allocator = context.allocator,
) -> Error {
	log.debug("build package: %s", opt.path)
	return nil
}

build_workspace :: proc(
	stdout, stderr: io.Writer,
	opt: command.Option_Workspace,
	allocator: mem.Allocator = context.allocator,
) -> Error {
	log.debug("build workspace: %s", opt.path)
	return nil
}

build :: proc(b: ^Build, allocator: mem.Allocator = context.allocator) -> Error {
	for pkg in b.workspace.packages {
		assert(pkg != nil, "package is nil")

		log.debugf("building package: %s", pkg.name)

		for mod in pkg.modules {
			assert(mod != nil, "module is nil")

			log.debugf("building module: %s", mod.name)

			scan(b, mod) or_return
		}
	}

	return nil
}

scan :: proc(b: ^Build, mod: ^Module, allocator: mem.Allocator = context.allocator) -> Error {
	data := os.read_entire_file_from_path(mod.filename, allocator) or_return
	t := &compiler.Tokenizer{}

	arena := virtual.Arena{}
	arena_allocator := virtual.arena_allocator(&arena)
	defer virtual.arena_free_all(&arena)

	compiler.tokenizer_init(t, mod.name, string(data), arena_allocator) or_return
	defer compiler.tokenizer_destroy(t)

	compiler.tokenizer_scan(t) or_return

	// TODO(ME): remove
	for tok in t.tokens {
		fmt.wprintfln(
			b.stdout,
			"token: %s %02d:%02d -> %s",
			t.filename,
			tok.line,
			tok.column,
			tok.kind,
		)
	}

	// TODO(ME): remove
	for err in t.syntax_errors {
		fmt.wprintfln(
			b.stderr,
			"error: %s in %s %d:%d -> %d - %d\n\t%s\n\tat index %d",
			err.kind,
			t.filename,
			err.line,
			err.column,
			t.offset,
			err.offset,
			err.text,
			err.end_pos.column,
		)
	}

	return nil
}


package bet

import "base:runtime"
import "core:mem/virtual"
import "core:os"
import "core:path/filepath"

Workspace :: struct {
	arena:    virtual.Arena,
	version:  string,
	packages: [dynamic]^Package,
	filename: string,
}

@(require_results)
workspace_clone_string :: proc(w: ^Workspace, src: string) -> string {
	dst, err := virtual.make_slice(&w.arena, []byte, len(src))
	assert(err == nil)
	copy(dst, src)
	return string(dst)
}

@(require_results)
make_workspace_module :: proc(
	w: ^Workspace,
	filename: string,
	allocator := context.allocator,
	loc := #caller_location,
) -> (
	module: ^Module,
	err: Error,
) {
	assert(w != nil)

	arena_allocator := virtual.arena_allocator(&w.arena)

	qualified_name := get_qualified_name(filename, arena_allocator, loc) or_return
	module_filename := workspace_clone_string(w, filename)

	module = virtual.new(&w.arena, Module, loc) or_return
	module_init(module, allocator, loc)

	module.filename = module_filename
	module.qualified_name = qualified_name
	return module, nil
}

make_workspace_package_unnamed :: proc(
	w: ^Workspace,
	allocator := context.allocator,
	loc := #caller_location,
) -> (
	p: ^Package,
	err: Error,
) {
	return make_workspace_package(w, "", allocator, loc)
}

make_workspace_package :: proc(
	w: ^Workspace,
	filename: string,
	allocator := context.allocator,
	loc := #caller_location,
) -> (
	p: ^Package,
	err: Error,
) {
	assert(w != nil)
	p = virtual.new(&w.arena, Package, loc) or_return
	package_init(p, allocator, loc)
	p.filename = filename
	return p, nil
}

get_qualified_name :: proc(
	name: string,
	allocator := context.allocator,
	loc := #caller_location,
) -> (
	qualified_name: string,
	err: Error,
) {
	name := name
	dir := filepath.dir(name)
	name = filepath.short_stem(name)
	name = filepath.join({dir, name}, allocator) or_return
	qualified_name = filepath.replace_path_separators(name, '.', allocator) or_return
	return qualified_name, nil
}


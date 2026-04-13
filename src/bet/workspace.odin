package bet

import "base:runtime"
import "core:io"
import "core:mem/virtual"

Workspace :: struct {
	arena:           virtual.Arena,
	packages:        [dynamic]^Package,
	modules:         [dynamic]^Module,
	include_paths:   [dynamic]string,
	descriptor:      Maybe(^Module),
	error_syntax:    Error_Handler,
	version:         string,
	filename:        string,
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
	p: ^Package,
	filename: string,
	stdout, stderr: io.Writer,
	loc := #caller_location,
) -> (
	^Module,
	Error,
) {
	assert(w != nil)
	assert(p != nil)

	mod_filename := workspace_clone_string(w, filename)
	module, module_err := virtual.new(&w.arena, Module)
	if module_err != nil do return nil, module_err

	module_init(module, w, p, mod_filename, stdout, stderr)

	append(&w.modules, module)
	append(&p.modules, module)
	return module, nil
}

make_workspace_package_unnamed :: proc(
	w: ^Workspace,
	loc := #caller_location,
) -> (
	^Package,
	Error,
) {
	return make_workspace_package(w, "<implicity>", loc)
}

make_workspace_package :: proc(
	w: ^Workspace,
	path: string,
	loc := #caller_location,
) -> (
	p: ^Package,
	err: Error,
) {
	assert(w != nil)
	p = virtual.new(&w.arena, Package, loc) or_return
	package_init(p, w)
	p.path = path
	append(&w.packages, p)
	return p, nil
}

workspace_destroy_arena :: proc(work: ^Workspace) {
	virtual.arena_free_all(&work.arena)
}

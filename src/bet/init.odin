package bet

import "core:unicode/utf8"

tokenizer_init :: proc(
	t: ^Tokenizer,
	filename, data: string,
	error_handler: proc(filename: string, pos: Pos, format: string, args: ..any),
	flags: bit_set[Tokenizer_Flag] = {.Auto_Semicolon_Insertion},
) {

	assert(t != nil)

	auto_semicolon_insertion := .Auto_Semicolon_Insertion in flags
	preserve_newline := .Preserve_Newline in flags

	t^ = Tokenizer {
		filename = filename,
		data = data,
		pos = Pos{line = 1},
		auto_semicolon_insertion = auto_semicolon_insertion,
		preserve_newline = preserve_newline,
		handle_error = error_handler,
	}

	next_rune(t)
	if t.ch == utf8.RUNE_BOM {
		next_rune(t)
	}
}

parser_init :: proc(
	p: ^Parser,
	data: string,
	filename: string,
	error_handler: proc(filename: string, pos: Pos, format: string, args: ..any),
	flags: bit_set[Tokenizer_Flag] = {.Auto_Semicolon_Insertion},
) -> Error {

	assert(p != nil)
	assert(error_handler != nil)

	t: Tokenizer
	tokenizer_init(&t, filename, data, error_handler, flags)

	p^ = Parser {
		tokenizer = t,
	}

	advance_token(p)

	return nil
}

workspace_init :: proc(
	w: ^Workspace,
	allocator := context.allocator,
	loc := #caller_location,
) -> Error {
	assert(w != nil)
	packages := make_dynamic_array_len_cap([dynamic]^Package, 0, 0, allocator, loc) or_return

	w^ = Workspace{
		packages = packages,
	}

	return nil
}

package_init :: proc(
	p: ^Package,
	allocator := context.allocator,
	loc := #caller_location,
) -> Error {
	assert(p != nil)
	stmts := make_dynamic_array_len_cap([dynamic]^Ast_Stmt, 0, 0, allocator, loc) or_return

	p^ = Package {
		entry = stmts,
	}

	return nil
}

module_init :: proc(m: ^Module, allocator := context.allocator, loc := #caller_location) -> Error {
	assert(m != nil)

	decls := make_dynamic_array_len_cap([dynamic]^Ast_Decl, 0, 0, allocator, loc) or_return
	stmts := make_dynamic_array_len_cap([dynamic]^Ast_Stmt, 0, 0, allocator, loc) or_return

	m^ = Module {
		decls = decls,
		entry = stmts,
	}

	return nil
}


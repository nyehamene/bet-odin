package bet

import "core:io"
import "core:path/filepath"
import "core:unicode/utf8"

tokenizer_init :: proc(
	t: ^Tokenizer,
	module: ^Module,
	data: string,
	flags: bit_set[Tokenizer_Flag] = {.Auto_Semicolon_Insertion},
) -> Error {
	assert(t != nil)

	auto_semicolon_insertion := .Auto_Semicolon_Insertion in flags
	preserve_newline := .Preserve_Newline in flags

	t^ = Tokenizer {
		ctx = module,
		data = data,
		pos = Pos{line = 1},
		auto_semicolon_insertion = auto_semicolon_insertion,
		preserve_newline = preserve_newline,
	}

	next_rune(t)
	if t.ch == utf8.RUNE_BOM {
		next_rune(t)
	}
	return nil
}

parser_init :: proc(
	p: ^Parser,
	module: ^Module,
	data: string,
	flags: bit_set[Tokenizer_Flag] = {.Auto_Semicolon_Insertion},
) -> Error {

	assert(p != nil)
	assert(error_handler != nil)

	t: Tokenizer
	tokenizer_init(&t, module, data, flags)

	p^ = Parser {
		tokenizer = t,
		ctx       = module,
	}

	advance_token(p)
	return nil
}

workspace_init :: proc(w: ^Workspace, error_syntax: Error_Handler) -> Error {
	assert(w != nil)
	w.packages.allocator = ast_allocator(w)
	w.modules.allocator = ast_allocator(w)
	w.include_paths.allocator = ast_allocator(w)
	w.error_syntax = error_syntax
	return nil
}

package_init :: proc(p: ^Package, w: ^Workspace) -> Error {
	assert(p != nil)
	assert(w != nil)

	p^ = Package{}
	p.modules.allocator = ast_allocator(w)
	p.workspace = w
	return nil
}

module_init :: proc(
	m: ^Module,
	w: ^Workspace,
	p: ^Package,
	filename: string,
	stdout, stderr: io.Writer,
) -> Error {

	assert(m != nil)
	assert(w != nil)
	assert(w.error_syntax != nil)

	decls: [dynamic]^Ast_Var
	decls.allocator = ast_allocator(w)

	docs: [dynamic]^Ast_Doc
	docs.allocator = ast_allocator(w)

	stmts: [dynamic]^Ast_Stmt
	stmts.allocator = ast_allocator(w)

	name := filepath.base(filename)

	m^ = Module {
		workspace       = w,
		kind            = Module_Kind.Normal,
		decls           = decls,
		docs            = docs,
		stmts           = stmts,
		stdout          = stdout,
		stderr          = stderr,
		allow_component = true,
		error_syntax    = w.error_syntax,
		filename        = filename,
		name            = name,
		pkg             = p,
	}
	return nil
}


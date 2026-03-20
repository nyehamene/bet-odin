package bet

import "core:mem/virtual"
import "core:os"
import "core:unicode/utf8"

tokenizer_init :: proc(
	t: ^Tokenizer,
	filename, data: string,
	error_handler: proc(_: string, _: Pos, _: string, _: ..any),
	flags: bit_set[Tokenizer_Flag] = {.Auto_Semicolon_Insertion, .Preserve_Newline},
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

	tokenizer_next_rune(t)
	if t.ch == utf8.RUNE_BOM {
		tokenizer_next_rune(t)
	}
}

parser_init :: proc(
	p: ^Parser,
	filename: string,
	error_handler: proc(filename: string, pos: Pos, format: string, args: ..any),
	allocator := context.allocator,
	loc := #caller_location,
) -> Error {

	assert(error_handler != nil)

	data := os.read_entire_file_from_path(filename, context.temp_allocator, loc) or_return

	t: Tokenizer
	tokenizer_init(&t, filename, string(data), error_handler)

	p^ = Parser {
		tokenizer = t,
	}

	return nil
}

module_init :: proc(m: ^Module) {}

workspace_init :: proc(w: ^Workspace, pkgs: [dynamic]^Package) {
	arena: virtual.Arena
	w^ = Workspace {
		arena    = arena,
		packages = pkgs,
	}
}


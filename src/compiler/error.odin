package compiler

import "core:mem/virtual"
import "base:runtime"

Error :: union #shared_nil {
	runtime.Allocator_Error,
}

Token_Error_Kind :: enum u8 {
	None = 0,
	Unterminated_String,
	Illegal_Char,
	Invalid_Char,
	Invalid_Escape_Char,
	Invalid_Escape_Hex_Literal,
	Invalid_Escape_Hex_Digit,
	Invalid_String_Delimiter,
	Invalid_String_Char,
	Invalid_Color_Hex_Delimiter,
	Invalid_Color_Hex_Digit_Width,
	Invalid_Hex_Digit,
	Orphan_Carriage_Return,
}

Syntax_Error :: struct {
	using start_pos: Pos,
	end_pos:         Pos,
	kind:            Token_Error_Kind,
	text:            string,
}

tokenizer_add_syntax_error_at_pos :: proc(
	t: ^Tokenizer,
	token: ^Token,
	start_pos: Pos,
	kind: Token_Error_Kind,
	loc := #caller_location,
) {
	assert(t != nil)
	assert(token != nil)

	allocator := virtual.arena_allocator(&t.arena)

	end_pos := start_pos
	end_pos.column = start_pos.column - token.pos.column

	err := new(Syntax_Error, allocator, loc)
	err^ = Syntax_Error {
		start_pos = start_pos,
		kind      = kind,
		text      = token.text,
		end_pos   = end_pos,
	}
	append(&t.syntax_errors, err)
}


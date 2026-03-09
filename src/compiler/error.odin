package compiler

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
	using pos: Pos,
	error_pos: Pos,
	kind: Token_Error_Kind,
	text: string,
}

tokenizer_add_syntax_error_at_pos :: proc(t: ^Tokenizer, token: Token, error_pos: Pos, kind: Token_Error_Kind) {
	errors := t.syntax_errors[token.offset] or_else make_dynamic_array([dynamic]Syntax_Error)
	text := token.text
	pos := error_pos
	pos.column = error_pos.column - token.pos.column
	err := Syntax_Error{
		pos = error_pos,
		kind = kind,
		text = text,
		error_pos = pos,
	}
	append(&errors, err)
	t.syntax_errors[token.offset] = errors
}

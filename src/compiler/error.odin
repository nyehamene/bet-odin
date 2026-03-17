package compiler

import "base:runtime"
import "core:os"

Error :: union #shared_nil {
	runtime.Allocator_Error,
	os.Error,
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

error_syntax :: proc(t: ^Tokenizer, pos: Pos, format: string, args: ..any) {
	assert(t != nil)
	assert(t.handle_error != nil)
	t.handle_error(t.filename, pos, format, args)
	t.error_count += 1
}


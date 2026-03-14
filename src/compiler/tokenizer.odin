package compiler

import "base:runtime"
import "core:mem/virtual"
import "core:unicode/utf8"

Tokenizer :: struct {
	using pos:                Pos,
	arena:                    virtual.Arena,
	tokens:                   [dynamic]^Token,
	syntax_errors:            [dynamic]^Syntax_Error,
	data:                     string,
	filename:                 string,
	current_line_offset:      int,
	w:                        int,
	ch:                       rune,
	insert_semicolon:         bool,
	auto_semicolon_insertion: bool,
}

Tokenizer_Flag :: enum {
	Auto_Semicolon_Insertion,
}

tokenizer_scan :: proc(t: ^Tokenizer, loc := #caller_location) -> Error {
	for t.offset < len(t.data) {
		token := tokenizer_get_token(t, loc)
		_ = append(&t.tokens, token) or_return
	}
	return nil
}

tokenizer_init :: proc(
	t: ^Tokenizer,
	filename, data: string,
	flags: bit_set[Tokenizer_Flag] = {.Auto_Semicolon_Insertion},
	allocator := context.allocator,
	loc := #caller_location,
) -> Error {
	assert(t != nil, "tokenizer is nil")

	line_count := 0
	for c in data {
		if c == '\n' {
			line_count += 1
		}
	}

	token_count := line_count * 4
	token_arr := make_dynamic_array_len_cap([dynamic]^Token, 0, token_count, allocator, loc)
	syntax_errors := make_dynamic_array([dynamic]^Syntax_Error, allocator, loc)

	auto_semicolon_insertion := false
	if .Auto_Semicolon_Insertion in flags {
		auto_semicolon_insertion = true
	}

	arena := virtual.Arena{}

	t^ = Tokenizer {
		arena = arena,
		filename = filename,
		tokens = token_arr,
		syntax_errors = syntax_errors,
		data = data,
		pos = Pos{line = 1},
		auto_semicolon_insertion = auto_semicolon_insertion,
	}

	tokenizer_next_rune(t)

	if t.ch == utf8.RUNE_BOM {
		tokenizer_next_rune(t)
	}

	return nil
}

tokenizer_destroy :: proc(t: ^Tokenizer, loc := #caller_location) {
	assert(t != nil)
	delete_dynamic_array(t.syntax_errors, loc)
	delete_dynamic_array(t.tokens, loc)
	virtual.arena_free_all(&t.arena, loc)
}

tokenizer_get_token :: proc(t: ^Tokenizer, loc := #caller_location) -> ^Token {

	equal_either :: proc(ch, a, b: rune) -> bool {
		if ch == a || ch == b {
			return true
		}
		return false
	}

	allocator := virtual.arena_allocator(&t.arena)
	tokenizer_skip_whitespace(t)

	token := new(Token, allocator, loc)
	token.kind = .Invalid
	token.pos = t.pos

	ch := t.ch
	tokenizer_next_rune(t)

	// odinfmt: disable
	switch ch {
	case '+': token.kind = .Add
	case '%': token.kind = .Mod
	case '*': token.kind = .Mul
	case '-':
		token.kind = .Sub
		if t.ch == '-' {
			token.kind = .Ident_Dash
			tokenizer_skip_idents(t, allow_dash = true)
		}

	case '=': token.kind = .Assign
	case ']': token.kind = .Brace_Close
	case '[': token.kind = .Brace_Open
	case '}': token.kind = .Bracket_Close
	case '{': token.kind = .Bracket_Open
	case '^': token.kind = .Caret
	case ':': token.kind = .Colon
	case ',': token.kind = .Comma
	case '.': token.kind = .Dot
	case ')': token.kind = .Paren_Close
	case '(': token.kind = .Paren_Open
	case ';': token.kind = .Semicolon
	case '|': token.kind = .Vertical_Bar

	case '@': token.kind = .At
	case '&': token.kind = .Ampersand
	case '$': token.kind = .Dollar_Sign
	case '~': token.kind = .Tilde

	case '/':
		token.kind = .Quo
		if t.ch == '/' {
			// skip comment
			for t.offset < len(t.data) {
				if t.ch == '\n' {
					return tokenizer_get_token(t, loc)
				}
				tokenizer_next_rune(t)
			}
		}

	case '>':
		token.kind = .Greater_Than
		if t.ch == '=' {
			token.kind = .Greater_Than_Equal
		}
	case '<':
		token.kind = .Less_Than
		if t.ch == '=' {
			token.kind = .Less_Than_Equal
		}

	case '0' ..= '9':
		token.kind = .Number
		if ch == '0' && equal_either(t.ch, 'x', 'X') {
			token.kind = .Number_Hex
			tokenizer_next_rune(t)
			tokenizer_skip_hex_digits(t)
			break
		}
		if ch == '0' && equal_either(t.ch, 'b', 'B') {
			token.kind = .Number_Bin
			tokenizer_next_rune(t)
			tokenizer_skip_binary_digits(t)
			break
		}
		if ch == '0' && equal_either(t.ch, 'c', 'C') {
			token.kind = .Number_Oct
			tokenizer_next_rune(t)
			tokenizer_skip_octal_digits(t)
			break
		}

		tokenizer_skip_digits(t)

		if t.ch == '.' && tokenizer_peek_rune(t) != '.' {
			token.kind = .Number_Real
			tokenizer_next_rune(t)
			tokenizer_skip_digits(t)

			if equal_either(t.ch, 'e', 'E') {
				tokenizer_next_rune(t)
				if equal_either(t.ch, '+', '-') {
					tokenizer_next_rune(t)
				}
				tokenizer_skip_digits(t)
			}
		}

		if is_alpha(t.ch) {
			token.kind = .Size
			tokenizer_skip_idents(t)
		}

	case '#':
		token.kind = .Color_Hex
		tokenizer_skip_hex_digits(t)

	case '"':
		token.kind = .String
		for t.offset < len(t.data) {
			ch = t.ch
			if ch == '\n' {
				break
			}
			if ch == '\\' && tokenizer_peek_rune(t) == '{' {
				token.kind = .String_Template
				tokenizer_next_rune(t)
			}
			tokenizer_next_rune(t)
			if ch == '"' {
				break
			}
		}

	case '\\':
		token.kind = .String_Line
		for t.offset < len(t.data) {
			ch = t.ch
			if ch == '\n' {
				break
			}
			if ch == '\\' && tokenizer_peek_rune(t) == '{' {
				token.kind = .String_Line_Template
				tokenizer_next_rune(t)
			}
			tokenizer_next_rune(t)
		}

	case 'a' ..= 'z', 'A' ..= 'Z':
		token.kind = .Ident
		tokenizer_skip_idents(t)

		if t.ch == '-' {
			token.kind = .Ident_Dash
			tokenizer_skip_idents(t, allow_dash=true)
			break
		}

		ident := t.data[token.offset: t.offset]
		for keyword in Token_Kind._keyword_start + Token_Kind(1) ..< Token_Kind._keyword_end {
			if token_kind_string[keyword] == ident {
				token.kind = keyword
				break
			}
		}

	case '_':
		token.kind = .Ident_Blank
		if is_alpha_numeric(t.ch, allow_undercore = true) {
			token.kind = .Ident
			tokenizer_skip_idents(t)
		}

	case utf8.RUNE_EOF, '\x00':
		token.kind = .EOF
		if t.insert_semicolon {
			t.insert_semicolon = false
			token.kind = .Semicolon
			token.text = "\n"
			return token
		}

	case utf8.RUNE_ERROR:
		// illegal character
		tokenizer_add_syntax_error_at_pos(t, token, token.pos, .Illegal_Char, loc)

	case '\n':
		token.kind = .Semicolon
		t.insert_semicolon = false

	case:
		token.kind = .Invalid
		tokenizer_add_syntax_error_at_pos(t, token, token.pos, .Invalid_Char, loc)
	}
	// odinfmt: enable


	// automatic semicolon insertion
	#partial switch token.kind {
	case .Ident,
	     .Ident_Blank,
	     .Ident_Dash,
	     .Paren_Close,
	     .Brace_Close,
	     .Bracket_Close,
	     .Number,
	     .Number_Bin,
	     .Number_Hex,
	     .Number_Oct,
	     .Number_Real,
	     .String,
	     .String_Line,
	     .Size,
	     .Color_Hex,
	     .True,
	     .False:
		t.insert_semicolon = true && t.auto_semicolon_insertion
	case:
		t.insert_semicolon = false
	}

	text := t.data[token.offset:t.offset]
	token.text = text


	// validation
	#partial switch token.kind {
	case .Color_Hex:
		tokenizer_validate_color_hex(t, token, text)

	case .String, .String_Template:
		tokenizer_validate_string_literal(t, token, text)

	case .String_Line, .String_Line_Template:
		tokenizer_validate_string_line_literal(t, token, text)

	case .Number, .Number_Bin, .Number_Hex, .Number_Oct, .Number_Real, .Size:
		tokenizer_validate_number_literal(t, token, text)

	case .Ident, .Ident_Dash:
		tokenizer_validate_ident(t, token, text)
	}

	return token
}

tokenizer_next_rune :: proc(t: ^Tokenizer) -> rune {
	assert(t != nil, "tokenizer is nil")

	if t.offset < len(t.data) {
		// advance
		t.offset += t.w
		t.column = t.offset - t.current_line_offset
		t.ch, t.w = utf8.decode_rune_in_string(t.data[t.offset:])
	}

	if t.offset >= len(t.data) {
		t.ch = utf8.RUNE_EOF
		t.w = 1
	}
	return t.ch
}

@(private = "file")
tokenizer_skip_whitespace :: proc(t: ^Tokenizer) -> rune {
	assert(t != nil, "tokenizer is nil")

	for t.offset < len(t.data) {
		switch t.ch {
		case ' ', '\t', '\r', '\f', '\v':
			tokenizer_next_rune(t)
		case '\n':
			t.line += 1
			t.column = 1
			t.current_line_offset = t.offset
			if !t.insert_semicolon {
				tokenizer_next_rune(t)
				break
			}
			return t.ch
		case:
			return t.ch
		}
	}
	return t.ch
}

@(private = "file")
tokenizer_peek_rune :: proc(t: ^Tokenizer) -> (ch: rune) {
	prev := t^
	ch = tokenizer_next_rune(t)
	t^ = prev
	return ch
}

@(private = "file")
tokenizer_skip_idents :: proc(
	t: ^Tokenizer,
	allow_underscore: bool = true,
	allow_dash: bool = false,
) {
	for t.offset < len(t.data) {
		switch t.ch {
		case 'a' ..= 'z', 'A' ..= 'Z':
			tokenizer_next_rune(t)
		case:
			if allow_underscore && t.ch == '_' {
				tokenizer_next_rune(t)
				continue
			}
			if allow_dash && t.ch == '-' {
				tokenizer_next_rune(t)
				continue
			}
			return
		}
	}
}

@(private = "file")
tokenizer_skip_digits :: proc(t: ^Tokenizer, allow_undercore: bool = true) {
	for t.offset < len(t.data) {
		switch t.ch {
		case '0' ..= '9':
			tokenizer_next_rune(t)
		case:
			if allow_undercore && t.ch == '_' {
				tokenizer_next_rune(t)
				continue
			}
			return
		}
	}
}

@(private = "file")
tokenizer_skip_hex_digits :: proc(t: ^Tokenizer, allow_undercore: bool = true) {
	for t.offset < len(t.data) {
		switch t.ch {
		case '0' ..= '9', 'a' ..= 'z', 'A' ..= 'Z':
			tokenizer_next_rune(t)
		case:
			if allow_undercore && t.ch == '_' {
				tokenizer_next_rune(t)
				continue
			}
			return
		}
	}
}

@(private = "file")
tokenizer_skip_binary_digits :: proc(t: ^Tokenizer, allow_undercore: bool = true) {
	for t.offset < len(t.data) {
		switch t.ch {
		case '0', '1':
			tokenizer_next_rune(t)
		case:
			if allow_undercore && t.ch == '_' {
				tokenizer_next_rune(t)
				continue
			}
			return
		}
	}
}

@(private = "file")
tokenizer_skip_octal_digits :: proc(t: ^Tokenizer, allow_undercore: bool = true) {
	for t.offset < len(t.data) {
		switch t.ch {
		case '0' ..= '7':
			tokenizer_next_rune(t)
		case:
			if allow_undercore && t.ch == '_' {
				tokenizer_next_rune(t)
				continue
			}
			return
		}
	}
}

is_alpha :: proc(r: rune, allow_undercore: bool = false) -> bool {
	switch r {
	case 'a' ..= 'z', 'A' ..= 'Z':
		return true
	case:
		if allow_undercore && r == '_' {
			return true
		}
		return false
	}
}

is_alpha_numeric :: proc(r: rune, allow_undercore: bool = false) -> bool {
	switch r {
	case 'a' ..= 'z', 'A' ..= 'Z':
		return true
	case:
		if allow_undercore && r == '_' {
			return true
		}
		return false
	}
}


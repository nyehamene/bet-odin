package bet

import "core:unicode/utf8"

Tokenizer :: struct {
	using pos:                Pos,
	data:                     string,
	ctx:                      ^Context,
	current_line_offset:      int,
	w:                        int,
	ch:                       rune,
	insert_semicolon:         bool,
	auto_semicolon_insertion: bool,
	preserve_newline:         bool,
}

Tokenizer_Flag :: enum {
	Auto_Semicolon_Insertion,
	Preserve_Newline,
}

get_token :: proc(t: ^Tokenizer, loc := #caller_location) -> (token: Token) {

	equal_either :: proc(ch, a, b: rune) -> bool {
		if ch == a || ch == b {
			return true
		}
		return false
	}

	tokenizer_skip_whitespace(t)

	token.kind = .Invalid
	token.pos = t.pos

	ch := t.ch
	next_rune(t)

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
	case ']': token.kind = .Bracket_Close
	case '[': token.kind = .Bracket_Open
	case '}': token.kind = .Brace_Close
	case '{': token.kind = .Brace_Open
	case '^': token.kind = .Caret
	case ':': token.kind = .Colon
	case ',': token.kind = .Comma
	case '.': token.kind = .Dot
	case ')': token.kind = .Paren_Close
	case '(': token.kind = .Paren_Open
	case '|': token.kind = .Vertical_Bar

	case '@': token.kind = .At
	case '&': token.kind = .Ampersand
	case '$': token.kind = .Dollar_Sign
	case '~': token.kind = .Tilde
	case '!': token.kind = .Bang
	case ';':
		token.kind = .Semicolon
		t.insert_semicolon = false

	case '\'':
		token.kind = .Quote
		if is_alpha(t.ch) {
			token.kind = .Keyword
			tokenizer_skip_idents(t)
		}

	case '/':
		token.kind = .Slash_F
		if t.ch == '/' {
			// skip comment
			for t.offset < len(t.data) {
				if t.ch == '\n' {
					return get_token(t)
				}
				next_rune(t)
			}
		} else if t.ch == '*' {
			depth := 0

			for t.offset < len(t.data) {
				ch = next_rune(t)

				if ch == '/' && t.ch == '*' {
					depth += 1
				}

				if ch == '*' && t.ch == '\\' {
					next_rune(t)
					if depth == 0 {
						return get_token(t)
					}
					depth -= 1
				}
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
			next_rune(t)
			tokenizer_skip_hex_digits(t)
			break
		}
		if ch == '0' && equal_either(t.ch, 'b', 'B') {
			token.kind = .Number_Bin
			next_rune(t)
			tokenizer_skip_binary_digits(t)
			break
		}
		if ch == '0' && equal_either(t.ch, 'c', 'C') {
			token.kind = .Number_Oct
			next_rune(t)
			tokenizer_skip_octal_digits(t)
			break
		}

		tokenizer_skip_digits(t)

		if t.ch == '.' && peek_rune(t) != '.' {
			token.kind = .Number_Real
			next_rune(t)
			tokenizer_skip_digits(t)

			if equal_either(t.ch, 'e', 'E') {
				next_rune(t)
				if equal_either(t.ch, '+', '-') {
					next_rune(t)
				}
				tokenizer_skip_digits(t)
			}
		}

		if is_alpha(t.ch) || t.ch == '%' {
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
			if ch == '\\' && peek_rune(t) == '{' {
				token.kind = .String_Template
				next_rune(t)
			}
			next_rune(t)
			if ch == '"' {
				break
			}
		}

	case '\\':

		switch t.ch {
		case '\\':
			next_rune(t)
			token.kind = .String_Line

			for t.offset < len(t.data) {
				if t.ch == '\n' {
					break
				}
				if t.ch == '\\' && peek_rune(t) == '{' {
					token.kind = .String_Line_Template
				}
				next_rune(t)
			}

		case:
			error_syntax(t, t.pos, "unexpected character: %v", ch)
		}

	case 'a' ..= 'z', 'A' ..= 'Z':
		token.kind = .Ident
		tokenizer_skip_idents(t)

		if t.ch == '-' {
			token.kind = .Ident_Dash
			tokenizer_skip_idents(t, allow_dash = true)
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
		token.kind = .Ident
		tokenizer_skip_idents(t)
		if t.ch == '-' {
			token.kind = .Ident_Dash
			tokenizer_skip_idents(t, allow_dash = true)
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
		error_syntax(t, t.pos, "illegal character: %q", ch)

	case '\n':
		if t.insert_semicolon {
			token.kind = .Semicolon
			t.insert_semicolon = false
			break
		}

		token.kind = .Newline

	case:
		token.kind = .Invalid
		error_syntax(t, t.pos, "invalid character: %q", ch)
	}
	// odinfmt: enable


	// automatic semicolon insertion
	#partial switch token.kind {
	case .Ident,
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
	     .String_Template,
	     .Size,
	     .Color_Hex,
	     .True,
	     .False,
	     .Important,
	     .Keyword:
		t.insert_semicolon = true && t.auto_semicolon_insertion

	case .String_Line, .String_Line_Template:
		if !t.auto_semicolon_insertion {
			t.insert_semicolon = false
			break
		}
		if t.ch == '\n' && peek_rune(t) == '\\' {
			t.insert_semicolon = false
			break
		}
		t.insert_semicolon = true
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

next_rune :: proc(t: ^Tokenizer) -> rune {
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
			next_rune(t)
		case '\n':
			t.line += 1
			t.column = 1
			t.current_line_offset = t.offset
			if t.insert_semicolon {
				return t.ch
			}
			if t.preserve_newline {
				return t.ch
			}
			next_rune(t)
		case:
			return t.ch
		}
	}
	return t.ch
}

@(private = "file")
peek_rune :: proc(t: ^Tokenizer) -> (ch: rune) {
	prev := t^
	ch = next_rune(t)
	t^ = prev
	return ch
}

@(private = "file")
tokenizer_skip_idents :: proc(
	t: ^Tokenizer,
	allow_underscore: bool = true,
	allow_number: bool = true,
	allow_dash: bool = false,
) {
	for t.offset < len(t.data) {
		switch t.ch {
		case 'a' ..= 'z', 'A' ..= 'Z':
			next_rune(t)
		case '0' ..= '9':
			if !allow_number do return
			next_rune(t)
		case '_':
			if !allow_underscore do return
			next_rune(t)
		case '-':
			if !allow_dash do return
			next_rune(t)
		case:
			return
		}
	}
}

@(private = "file")
tokenizer_skip_digits :: proc(t: ^Tokenizer, allow_undercore: bool = true) {
	for t.offset < len(t.data) {
		switch t.ch {
		case '0' ..= '9':
			next_rune(t)
		case:
			if allow_undercore && t.ch == '_' {
				next_rune(t)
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
			next_rune(t)
		case:
			if allow_undercore && t.ch == '_' {
				next_rune(t)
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
			next_rune(t)
		case:
			if allow_undercore && t.ch == '_' {
				next_rune(t)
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
			next_rune(t)
		case:
			if allow_undercore && t.ch == '_' {
				next_rune(t)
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


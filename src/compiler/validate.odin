package compiler

import "core:unicode/utf8"

@(private)
tokenizer_validate_string_line_literal :: proc(t: ^Tokenizer, token: Token, str: string) {
	assert(t != nil)

	pos := token.pos
	s := str

	if len(s) < 2 {
		error_syntax(t, pos, "invalid string delimiter")
		return
	}
	delim := s[0:2]
	if delim != "\\\\" {
		error_syntax(t, pos, "invalid string delimiter")
		return
	}

	s = s[2:]
	tokenizer_validate_string_content(t, token, s)
}

@(private)
tokenizer_validate_string_literal :: proc(t: ^Tokenizer, token: Token, str: string) {
	assert(t != nil)

	pos := token.pos

	s := str
	if len(s) < 2 {
		error_syntax(t, pos, "unterminated string literal: %s", s)
		return
	}

	quote := s[0]
	if s[0] != s[len(s) - 1] {
		error_syntax(t, pos, "unterminated string literal: %s", s)
	}

	if quote != '"' {
		error_syntax(t, pos, "invalid string delimiter: %q", quote)
	}

	s = s[1:]
	tokenizer_validate_string_content(t, token, s)
}

@(private = "file")
tokenizer_validate_string_content :: proc(
	t: ^Tokenizer,
	token: Token,
	str: string,
	line: bool = false,
) {
	assert(t != nil)

	pos := token.pos

	s := str[0:]
	i := 0

	for i < len(s) {
		c := s[i]
		switch {
		case c == '\\':
			i += 1
			if i >= len(s) {
				pos.column = token.column + i
				pos.offset = token.offset + i
				error_syntax(t, pos, "invalid escape character")
				break
			}

			switch s[i] {
			case '"', '\'', '\\', '/', 'b', 'n', 'r', 't', 'f':
				i += 1

			case '\r':
				if i + 1 < len(s) && s[i + 1] == '\n' {
					i += 2
				} else {
					pos.column = token.column + i
					pos.offset = token.offset + i
					error_syntax(t, pos, "orphan carriage return")
				}
			case '\n':
				i += 1
			case 'u':
				if i >= len(s) {
					pos.column = token.column + i
					pos.offset = token.offset + i
					error_syntax(t, pos, "invalid escape character")
					break
				}
				i += 1
				hex := s[i:]
				if len(hex) < 4 {
					pos.column = token.column + i
					pos.offset = token.offset + i
					error_syntax(t, pos, "invalid escape character")
					i += len(hex)
					break
				}

				hex = hex[:4]
				i += 4

				for j := 0; j < 4; j += 1 {
					c := hex[j]
					switch c {
					case '0' ..= '9', 'a' ..= 'z', 'A' ..= 'Z':
					// Okay
					case:
						pos.column = token.column + i
						pos.offset = token.offset + i
						error_syntax(t, pos, "invalid escape character: %s", c)
					}
				}

			case:
				pos.column = token.column + i
				pos.offset = token.offset + i
				error_syntax(t, pos, "invalid escape char: %s", s[i])
			}

		case c < ' ':
			pos.column = token.column + i
			pos.offset = token.offset + i
			error_syntax(t, pos, "invalid string char: %s", c)

		case c < utf8.RUNE_SELF:
			i += 1

		case:
			if !line && c == '"' {
				pos.column = token.column + i
				pos.offset = token.offset + i
				error_syntax(t, pos, "invalid string char: %s", c)
				break
			}
			r, width := utf8.decode_rune_in_string(s[i:])
			if r == utf8.RUNE_ERROR && width == 1 {
				pos.column = token.column + i
				pos.offset = token.offset + i
				error_syntax(t, pos, "invalid string char")
				break
			}
			i += width
		}
	}
}

@(private)
tokenizer_validate_color_hex :: proc(t: ^Tokenizer, token: Token, hex: string) {
	assert(len(hex) != 0)

	pos := token.pos
	hash := hex[0]

	if hash != '#' {
		error_syntax(t, pos, "invalid color hex delimiter")
	}

	// hex digits (without delimiter)
	hex := hex[1:]
	if len(hex) != 3 && len(hex) != 6 {
		error_syntax(t, pos, "invalid color hex digit width")
	}

	for digit, i in hex {
		switch digit {
		case '0' ..= '9', 'a' ..= 'z', 'A' ..= 'Z':
		// okay
		case:
			pos.column = token.column + i
			pos.offset = token.offset + i
			error_syntax(t, pos, "invalid hex digit")
		}
	}
}

@(private)
tokenizer_validate_number_literal :: proc(t: ^Tokenizer, token: Token, num: string) {
	assert(t != nil)
	// TBD: implement validation
}

@(private)
tokenizer_validate_ident :: proc(t: ^Tokenizer, token: Token, num: string) {
	assert(t != nil)
	// TBD: implement validation
}


package bet

import "core:testing"

error_handler_t :: proc(_: string, _: Pos, _: string, _: ..any) {
	panic("test failed")
}

@(test)
test_tokenizer_punctuation :: proc(t: ^testing.T) {
	Test_Case :: struct {
		expected: Token_Kind,
		data:     string,
	}

	test_cases := []Test_Case {
		Test_Case{expected = .Add, data = "+"},
		Test_Case{expected = .Mod, data = "%"},
		Test_Case{expected = .Mul, data = "*"},
		Test_Case{expected = .Sub, data = "-"},
		Test_Case{expected = .Quo, data = "/"},
	}

	for test_case in test_cases {
		tk: Tokenizer
		tokenizer_init(&tk, "test", test_case.data, error_handler_t)

		token := tokenizer_get_token(&tk)
		testing.expect_value(t, token.kind, test_case.expected)
		testing.expect_value(t, token.text, test_case.data)
	}
}

@(test)
test_tokenizer_identifiers :: proc(t: ^testing.T) {
	Test_Case :: struct {
		expected: Token_Kind,
		data:     string,
	}

	test_cases := []Test_Case {
		Test_Case{expected = .Ident_Blank, data = "_"},
		Test_Case{expected = .Ident, data = "foo"},
		Test_Case{expected = .Ident, data = "__"},
		Test_Case{expected = .Ident, data = "_foo"},
		Test_Case{expected = .Ident_Dash, data = "foo-bar"},
		Test_Case{expected = .Ident_Dash, data = "--foo"},
		Test_Case{expected = .Ident_Dash, data = "--foo-bar"},
		Test_Case{expected = .Ident_Dash, data = "--foo_bar"},
		Test_Case{expected = .Ident_Dash, data = "--foo_bar-baz"},
		Test_Case{expected = .Ident_Dash, data = "--_foo-bar"},
	}

	for test_case in test_cases {
		tk: Tokenizer
		tokenizer_init(&tk, "test", test_case.data, error_handler_t)

		token := tokenizer_get_token(&tk)
		testing.expect_value(t, token.kind, test_case.expected)
		testing.expect_value(t, token.text, test_case.data)
	}
}

@(test)
test_tokenizer_keywords :: proc(t: ^testing.T) {
	Test_Case :: struct {
		expected: Token_Kind,
		data:     string,
	}

	test_cases := []Test_Case {
		Test_Case{expected = .Component, data = "component"},
		Test_Case{expected = .Enum, data = "enum"},
		Test_Case{expected = .Struct, data = "struct"},
		Test_Case{expected = .Style, data = "style"},
		Test_Case{expected = .True, data = "true"},
		Test_Case{expected = .False, data = "false"},
	}

	for test_case in test_cases {
		tk: Tokenizer
		tokenizer_init(&tk, "test", test_case.data, error_handler_t)

		token := tokenizer_get_token(&tk)
		testing.expect_value(t, token.kind, test_case.expected)
		testing.expect_value(t, token.text, test_case.data)
	}
}

@(test)
test_tokenizer_numbers :: proc(t: ^testing.T) {
	Test_Case :: struct {
		expected: Token_Kind,
		data:     string,
	}

	test_cases := []Test_Case {
		Test_Case{expected = .Number, data = "0"},
		Test_Case{expected = .Number, data = "123"},
		Test_Case{expected = .Number, data = "10_000"},
		Test_Case{expected = .Number_Hex, data = "0xfff_fff"},
		Test_Case{expected = .Number_Hex, data = "0xFF"},
		Test_Case{expected = .Number_Bin, data = "0b1010"},
		Test_Case{expected = .Number_Bin, data = "0b10_10"},
		Test_Case{expected = .Number_Real, data = "0.10_000"},
		Test_Case{expected = .Number_Real, data = "10_000.5e9"},
		Test_Case{expected = .Number_Real, data = "10_000.5e+9"},
		Test_Case{expected = .Number_Real, data = "10_000.5e-9"},
		Test_Case{expected = .Number_Oct, data = "0c75"},
		Test_Case{expected = .Size, data = "100px"},
		Test_Case{expected = .Size, data = "99.5px"},
		Test_Case{expected = .Size, data = "99.5e5px"},
	}

	for test_case in test_cases {
		tk: Tokenizer
		tokenizer_init(&tk, "test", test_case.data, error_handler_t)

		token := tokenizer_get_token(&tk)
		testing.expect_value(t, token.kind, test_case.expected)
		testing.expect_value(t, token.text, test_case.data)
	}
}

@(test)
test_tokenizer_strings :: proc(t: ^testing.T) {
	Test_Case :: struct {
		expected: Token_Kind,
		data:     string,
	}

	test_cases := []Test_Case {
		Test_Case{expected = .String, data = `""`},
		Test_Case{expected = .String, data = `"hellope"`},
		Test_Case{expected = .String, data = `"\"`},
		Test_Case{expected = .String_Line, data = `\\`},
		Test_Case{expected = .String_Line, data = `\\\\`},
		Test_Case{expected = .String_Line, data = `\\hellope`},
	}

	for test_case in test_cases {
		tk: Tokenizer
		tokenizer_init(&tk, "test", test_case.data, error_handler_t)

		token := tokenizer_get_token(&tk)
		testing.expect_value(t, token.kind, test_case.expected)
		testing.expect_value(t, token.text, test_case.data)
	}
}

@(test)
test_tokenizer_color_hex :: proc(t: ^testing.T) {
	Test_Case :: struct {
		expected: Token_Kind,
		data:     string,
	}

	test_cases := []Test_Case {
		Test_Case{expected = .Color_Hex, data = "#fff"},
		Test_Case{expected = .Color_Hex, data = "#ffffff"},
		Test_Case{expected = .Color_Hex, data = "#FFFFFF"},
	}

	for test_case in test_cases {
		tk: Tokenizer
		tokenizer_init(&tk, "test", test_case.data, error_handler_t)

		token := tokenizer_get_token(&tk)
		testing.expect_value(t, token.kind, test_case.expected)
		testing.expect_value(t, token.text, test_case.data)
	}
}

@(test)
test_tokenizer_comments :: proc(t: ^testing.T) {
	input := `// this is a comment
foo`

	tk: Tokenizer
	tokenizer_init(&tk, "test", input, error_handler_t)

	token := tokenizer_get_token(&tk)
	testing.expect_value(t, token.kind, Token_Kind.Ident)
	testing.expect_value(t, token.text, "foo")
}

@(test)
test_tokenizer_pos :: proc(t: ^testing.T) {
	input := `
	foobar`

	tk: Tokenizer
	tokenizer_init(&tk, "test", input, error_handler_t)

	token := tokenizer_get_token(&tk)

	testing.expect_value(t, token.line, 2)
	testing.expect_value(t, token.column, 2)
	testing.expect_value(t, token.offset, 2)
	testing.expect_value(t, token.text, "foobar")
}

@(test)
test_tokenizer_preserve_newline :: proc(t: ^testing.T) {
	input := "\nfoo"

	tk: Tokenizer
	tokenizer_init(&tk, "test", input, error_handler_t, {.Preserve_Newline})

	token := tokenizer_get_token(&tk)
	testing.expect_value(t, token.kind, Token_Kind.Newline)
	testing.expect_value(t, token.text, "\n")
}

@(test)
test_tokenizer_auto_semicolon_insertion :: proc(t: ^testing.T) {
	input := "foo\n"

	tk: Tokenizer
	tokenizer_init(&tk, "test", input, error_handler_t, {.Auto_Semicolon_Insertion})

	ident := tokenizer_get_token(&tk)
	testing.expect_value(t, ident.kind, Token_Kind.Ident)
	testing.expect_value(t, ident.text, "foo")

	semi := tokenizer_get_token(&tk)
	testing.expect_value(t, semi.kind, Token_Kind.Semicolon)
	testing.expect_value(t, semi.text, "\n")
}

@(test)
test_tokenizer_no_preserve_newline :: proc(t: ^testing.T) {
	input := "\nfoo"

	tk: Tokenizer
	tokenizer_init(&tk, "test", input, error_handler_t)

	token := tokenizer_get_token(&tk)
	testing.expect_value(t, token.kind, Token_Kind.Ident)
	testing.expect_value(t, token.text, "foo")
}

@(test)
test_tokenizer_no_auto_semicolon_insertion :: proc(t: ^testing.T) {
	input := "foo\n"

	tk: Tokenizer
	tokenizer_init(&tk, "test", input, error_handler_t, {.Preserve_Newline})

	ident := tokenizer_get_token(&tk)
	testing.expect_value(t, ident.kind, Token_Kind.Ident)
	testing.expect_value(t, ident.text, "foo")

	newline := tokenizer_get_token(&tk)
	testing.expect_value(t, newline.kind, Token_Kind.Newline)
	testing.expect_value(t, newline.text, "\n")
}

@(test)
test_tokenizer_both_auto_semicolon_insertion_and_preserve_newline_flags :: proc(t: ^testing.T) {
	input := "foo\n\n"

	tk: Tokenizer
	tokenizer_init(&tk, "test", input, error_handler_t, {.Auto_Semicolon_Insertion, .Preserve_Newline})

	ident := tokenizer_get_token(&tk)
	testing.expect_value(t, ident.kind, Token_Kind.Ident)
	testing.expect_value(t, ident.text, "foo")

	semi := tokenizer_get_token(&tk)
	testing.expect_value(t, semi.kind, Token_Kind.Semicolon)
	testing.expect_value(t, semi.text, "\n")

	newline := tokenizer_get_token(&tk)
	testing.expect_value(t, newline.kind, Token_Kind.Newline)
	testing.expect_value(t, newline.text, "\n")
}


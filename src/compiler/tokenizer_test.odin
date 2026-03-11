package compiler

import "core:fmt"
import "core:testing"
import "core:strings"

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
		tokenizer_init(&tk, "test", test_case.data)
		defer tokenizer_destroy(&tk)

		err := tokenizer_scan(&tk)
		testing.expect(t, err == nil, fmt.tprintf("tokenizer_scan error: %v", err))

		testing.expect_value(t, len(tk.tokens), 1)
		testing.expect_value(t, tk.tokens[0].kind, test_case.expected)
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
		tokenizer_init(&tk, "test", test_case.data)
		defer tokenizer_destroy(&tk)

		tokenizer_scan(&tk)

		testing.expect_value(t, len(tk.tokens), 1)
		testing.expect_value(t, tk.tokens[0].kind, test_case.expected)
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
		tokenizer_init(&tk, "test", test_case.data)
		defer tokenizer_destroy(&tk)

		tokenizer_scan(&tk)

		testing.expect_value(t, len(tk.tokens), 1)
		testing.expect_value(t, tk.tokens[0].kind, test_case.expected)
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
		tokenizer_init(&tk, "test", test_case.data)
		defer tokenizer_destroy(&tk)

		tokenizer_scan(&tk)

		testing.expect_value(t, len(tk.tokens), 1)
		testing.expect_value(t, tk.tokens[0].kind, test_case.expected)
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
		tokenizer_init(&tk, "test", test_case.data)
		defer tokenizer_destroy(&tk)

		tokenizer_scan(&tk)

		testing.expect_value(t, len(tk.tokens), 1)
		testing.expect_value(t, tk.tokens[0].kind, test_case.expected)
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
		tokenizer_init(&tk, "test", test_case.data)
		defer tokenizer_destroy(&tk)

		tokenizer_scan(&tk)

		testing.expect_value(t, len(tk.tokens), 1)
		testing.expect_value(t, tk.tokens[0].kind, test_case.expected)
	}
}

@(test)
test_tokenizer_comments :: proc(t: ^testing.T) {
	input := `// this is a comment
foo`

	tk: Tokenizer
	tokenizer_init(&tk, "test", input)
	defer tokenizer_destroy(&tk)

	tokenizer_scan(&tk)

	testing.expect_value(t, len(tk.tokens), 1)
	testing.expect_value(t, tk.tokens[0].kind, Token_Kind.Ident)
	testing.expect_value(t, tk.tokens[0].text, "foo")
}

@(test)
test_tokenizer_multiline :: proc(t: ^testing.T) {
	input := `
	100
	foo
	"hellope"`

	expected_kinds := []Token_Kind{.Number, .Ident, .String}
	texts := []string{"100", "foo", `"hellope"`}

	tk: Tokenizer
	tokenizer_init(&tk, "test", input, flags={})
	defer tokenizer_destroy(&tk)

	tokenizer_scan(&tk)

	testing.expect_value(t, len(tk.tokens), 3)

	for token, i in tk.tokens {
		testing.expect_value(t, token.kind, expected_kinds[i])
		testing.expect_value(t, token.text, texts[i])
	}
}

@(test)
test_tokenizer_compound :: proc(t: ^testing.T) {
	input := `component {
	foo: bar;
	baz: #fff;
}`

	tk: Tokenizer
	tokenizer_init(&tk, "test", input)
	defer tokenizer_destroy(&tk)

	tokenizer_scan(&tk)

	testing.expect(t, len(tk.tokens) > 0, "expected tokens")

	kind_map := make(map[Token_Kind]int, context.allocator)
	defer delete(kind_map)

	for tok in tk.tokens {
		kind_map[tok.kind] += 1
	}

	testing.expect_value(t, kind_map[Token_Kind.Component], 1)
	testing.expect_value(t, kind_map[Token_Kind.Bracket_Open], 1)
	testing.expect_value(t, kind_map[Token_Kind.Bracket_Close], 1)
	testing.expect_value(t, kind_map[Token_Kind.Ident], 3)
	testing.expect_value(t, kind_map[Token_Kind.Colon], 2)
	testing.expect_value(t, kind_map[Token_Kind.Semicolon], 2)
	testing.expect_value(t, kind_map[Token_Kind.Color_Hex], 1)
}

@(test)
test_tokenizer_pos :: proc(t: ^testing.T) {
	input := `
	foobar`

	tk: Tokenizer
	tokenizer_init(&tk, "test", input)
	defer tokenizer_destroy(&tk)

	tokenizer_scan(&tk)

	testing.expect_value(t, tk.tokens[0].line, 2)
	testing.expect_value(t, tk.tokens[0].column, 2)
	testing.expect_value(t, tk.tokens[0].offset, 2)
	testing.expect_value(t, tk.tokens[0].text, "foobar")
}

@(test)
test_tokenizer_eof :: proc(t: ^testing.T) {
	input := `foo `

	tk: Tokenizer
	tokenizer_init(&tk, "test", input)
	defer tokenizer_destroy(&tk)

	tokenizer_scan(&tk)

	testing.expect_value(t, len(tk.tokens), 2)
	testing.expect_value(t, tk.tokens[0].kind, Token_Kind.Ident)
	testing.expect_value(t, tk.tokens[0].text, "foo")

	testing.expect_value(t, tk.tokens[1].kind, Token_Kind.Semicolon)
	testing.expect(t, tk.tokens[1].text == "\n", strings.join({"expected \\n got", tk.tokens[1].text}, " ", context.temp_allocator))
}


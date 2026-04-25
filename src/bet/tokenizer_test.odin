package bet

import "core:io"
import "core:mem/virtual"
import "core:strings"
import "core:testing"

@(private = "file")
test_tokenizer_context_new :: proc(
	alloc := context.allocator,
	loc := #caller_location,
) -> (
	^Workspace,
	^Module,
) {
	w := new(Workspace, alloc, loc)
	workspace_init(w, error_handler)

	p, err := make_workspace_package_unnamed(w, loc)
	assert(err == nil)

	out_sb := strings.builder_make_none(alloc, loc)
	err_sb := strings.builder_make_none(alloc, loc)

	stdout := strings.to_writer(&out_sb)
	stderr := strings.to_writer(&err_sb)

	module, err_m := make_workspace_module(w, p, "test.bet", stdout, stderr)
	assert(err_m == nil)

	return w, module
}

@(private)
test_context_destroy :: proc(w: ^Workspace) {
	virtual.arena_free_all(&w.arena)
	free(w)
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
		Test_Case{expected = .Slash_F, data = "/"},
		Test_Case{expected = .Quote, data = "'"},
	}

	w, ctx := test_tokenizer_context_new()
	defer test_context_destroy(w)

	for test_case in test_cases {
		tk: Tokenizer
		tokenizer_init(&tk, ctx, test_case.data)

		token := get_token(&tk)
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
		Test_Case{expected = .Ident, data = "_"},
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

	w, ctx := test_tokenizer_context_new()
	defer test_context_destroy(w)

	for test_case in test_cases {
		tk: Tokenizer
		tokenizer_init(&tk, ctx, test_case.data)

		token := get_token(&tk)
		testing.expect_value(t, token.kind, test_case.expected)
		testing.expect_value(t, token.text, test_case.data)
	}
}

@(test)
test_tokenizer_keyword :: proc(t: ^testing.T) {
	Test_Case :: struct {
		expected: Token_Kind,
		data:     string,
		text:     string,
	}

	test_cases := []Test_Case{Test_Case{expected = .Keyword, data = "'foo", text = "'foo"}}

	w, ctx := test_tokenizer_context_new()
	defer test_context_destroy(w)

	for test_case in test_cases {
		tk: Tokenizer
		tokenizer_init(&tk, ctx, test_case.data)

		token := get_token(&tk)
		testing.expect_value(t, token.kind, test_case.expected)
		testing.expect_value(t, token.text, test_case.text)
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
		Test_Case{expected = .Css, data = "css"},
		Test_Case{expected = .True, data = "true"},
		Test_Case{expected = .False, data = "false"},
		Test_Case{expected = .Import, data = "import"},
		Test_Case{expected = .Require, data = "require"},
		Test_Case{expected = .Include, data = "include"},
		Test_Case{expected = .Public, data = "public"},
		Test_Case{expected = .Private, data = "private"},
	}

	w, ctx := test_tokenizer_context_new()
	defer test_context_destroy(w)

	for test_case in test_cases {
		tk: Tokenizer
		tokenizer_init(&tk, ctx, test_case.data)

		token := get_token(&tk)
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

	w, ctx := test_tokenizer_context_new()
	defer test_context_destroy(w)

	for test_case in test_cases {
		tk: Tokenizer
		tokenizer_init(&tk, ctx, test_case.data)

		token := get_token(&tk)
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
		Test_Case{expected = .String_Line, data = `\\ hellope`},
	}

	w, ctx := test_tokenizer_context_new()
	defer test_context_destroy(w)

	for test_case in test_cases {
		tk: Tokenizer
		tokenizer_init(&tk, ctx, test_case.data)

		token := get_token(&tk)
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

	w, ctx := test_tokenizer_context_new()
	defer test_context_destroy(w)

	for test_case in test_cases {
		tk: Tokenizer
		tokenizer_init(&tk, ctx, test_case.data)

		token := get_token(&tk)
		testing.expect_value(t, token.kind, test_case.expected)
		testing.expect_value(t, token.text, test_case.data)
	}
}

@(test)
test_tokenizer_comments :: proc(t: ^testing.T) {
	input := `// this is a comment
foo`

	w, ctx := test_tokenizer_context_new()
	defer test_context_destroy(w)

	tk: Tokenizer
	tokenizer_init(&tk, ctx, input)

	token := get_token(&tk)
	testing.expect_value(t, token.kind, Token_Kind.Ident)
	testing.expect_value(t, token.text, "foo")
}

@(test)
test_tokenizer_pos :: proc(t: ^testing.T) {
	input := `
	foobar`

	w, ctx := test_tokenizer_context_new()
	defer test_context_destroy(w)

	tk: Tokenizer
	tokenizer_init(&tk, ctx, input)

	token := get_token(&tk)

	testing.expect_value(t, token.line, 2)
	testing.expect_value(t, token.column, 2)
	testing.expect_value(t, token.offset, 2)
	testing.expect_value(t, token.text, "foobar")
}

@(test)
test_tokenizer_preserve_newline :: proc(t: ^testing.T) {
	input := "\nfoo"

	w, ctx := test_tokenizer_context_new()
	defer test_context_destroy(w)

	tk: Tokenizer
	tokenizer_init(&tk, ctx, input, {.Preserve_Newline})

	token := get_token(&tk)
	testing.expect_value(t, token.kind, Token_Kind.Newline)
	testing.expect_value(t, token.text, "\n")
}

@(test)
test_tokenizer_auto_semicolon_insertion :: proc(t: ^testing.T) {
	input := "foo\n"

	w, ctx := test_tokenizer_context_new()
	defer test_context_destroy(w)

	tk: Tokenizer
	tokenizer_init(&tk, ctx, input, {.Auto_Semicolon_Insertion})

	ident := get_token(&tk)
	testing.expect_value(t, ident.kind, Token_Kind.Ident)
	testing.expect_value(t, ident.text, "foo")

	semi := get_token(&tk)
	testing.expect_value(t, semi.kind, Token_Kind.Semicolon)
	testing.expect_value(t, semi.text, "\n")
}

@(test)
test_tokenizer_no_preserve_newline :: proc(t: ^testing.T) {
	input := "\nfoo"

	w, ctx := test_tokenizer_context_new()
	defer test_context_destroy(w)

	tk: Tokenizer
	tokenizer_init(&tk, ctx, input)

	token := get_token(&tk)
	testing.expect_value(t, token.kind, Token_Kind.Ident)
	testing.expect_value(t, token.text, "foo")
}

@(test)
test_tokenizer_no_auto_semicolon_insertion :: proc(t: ^testing.T) {
	input := "foo\n"

	w, ctx := test_tokenizer_context_new()
	defer test_context_destroy(w)

	tk: Tokenizer
	tokenizer_init(&tk, ctx, input, {.Preserve_Newline})

	ident := get_token(&tk)
	testing.expect_value(t, ident.kind, Token_Kind.Ident)
	testing.expect_value(t, ident.text, "foo")

	newline := get_token(&tk)
	testing.expect_value(t, newline.kind, Token_Kind.Newline)
	testing.expect_value(t, newline.text, "\n")
}

@(test)
test_tokenizer_both_auto_semicolon_insertion_and_preserve_newline_flags :: proc(t: ^testing.T) {
	input := "foo\n\n"

	w, ctx := test_tokenizer_context_new()
	defer test_context_destroy(w)

	tk: Tokenizer
	tokenizer_init(&tk, ctx, input, {.Auto_Semicolon_Insertion, .Preserve_Newline})

	ident := get_token(&tk)
	testing.expect_value(t, ident.kind, Token_Kind.Ident)
	testing.expect_value(t, ident.text, "foo")

	semi := get_token(&tk)
	testing.expect_value(t, semi.kind, Token_Kind.Semicolon)
	testing.expect_value(t, semi.text, "\n")

	newline := get_token(&tk)
	testing.expect_value(t, newline.kind, Token_Kind.Newline)
	testing.expect_value(t, newline.text, "\n")
}


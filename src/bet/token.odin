package bet

Pos :: struct {
	offset:       int,
	line, column: int,
}

Token :: struct {
	using pos: Pos,
	text:      string,
	kind:      Token_Kind,
}

// odinfmt: disable
Token_Kind :: enum u8 {
	Invalid,
	EOF,
	Newline,

	Add,
	Mod,
	Mul,
	Sub,

	Assign,
	Brace_Close,   // }
	Brace_Open,    // {
	Bracket_Close, // ]
	Bracket_Open,  // [
	Caret,
	Colon,
	Comma,
	Dot,
	Paren_Close,   // )
	Paren_Open,    // (
	Semicolon,
	Vertical_Bar,

	Quote, // '
	Slash_F,

	Ampersand,   // &
	At,          // @
	Bang,        // !
	Dollar_Sign, // $
	Tilde,       // ~

	Greater_Than,
	Greater_Than_Equal,
	Less_Than,
	Less_Than_Equal,

	// literals
	Number,
	Number_Bin,
	Number_Hex,
	Number_Oct,
	Number_Real,

	Size,

	Color_Hex,

	String,
	String_Template,
	String_Line,
	String_Line_Template,

	// identifier
	Ident,
	Ident_Dash,
	Keyword,

	// keywords
	_keyword_start,

	Component,
	Current_Color,
	Enum,
	False,
	Struct,
	Css,
	True,
	Map,
	If,
	Cond,
	Important,
	Calc,
	Import,
	Require,
	Include,
	Public,
	Private,

	_keyword_end,
}
// odinfmt: enable


// odinfmt: disable
@(rodata)
token_kind_string := [Token_Kind]string{
	._keyword_start = "",
	._keyword_end = "",

	.Invalid = "",
	.EOF = "eof",
	.Newline = "\n",

	.Add = "+",
	.Mod = "%",
	.Mul = "*",
	.Sub = "-",
	.Assign = "=",
	.Brace_Close = "}",
	.Brace_Open = "{",
	.Bracket_Close = "]",
	.Bracket_Open = "[",
	.Caret = "^",
	.Colon = ":",
	.Comma = ",",
	.Dot = ".",
	.Paren_Close = ")",
	.Paren_Open = "(",
	.Semicolon = ";",
	.Vertical_Bar = "|",
	.Slash_F = "/",
	.At = "@",
	.Quote = "'",
	.Ampersand = "&",
	.Bang = "!",
	.Dollar_Sign = "$",
	.Tilde = "~",
	.Greater_Than = ">",
	.Greater_Than_Equal = ">=",
	.Less_Than = "<",
	.Less_Than_Equal = "<=",

	.Number = "number literal",
	.Number_Bin = "binary literal",
	.Number_Hex = "hexadecimal literal",
	.Number_Oct = "octal literal",
	.Number_Real = "real literal",

	.Size = "size literal",
	.Color_Hex = "hexadecimal color",

	.String = "string literal",
	.String_Template = "string template literal",
	.String_Line = "line string literal",
	.String_Line_Template = "line string template literal",

	.Ident = "identifier",
	.Ident_Dash = "css custom property",
	.Keyword = "keyword",

	.Component = "component",
	.Current_Color = "currentcolor",
	.Enum = "enum",
	.False = "false",
	.Struct = "struct",
	.Css = "css",
	.True = "true",
	.Map = "map",
	.If = "if",
	.Cond = "cond",
	.Important = "important",
	.Calc = "calc",
	.Import = "import",
	.Require = "require",
	.Include = "include",
	.Public = "public",
	.Private = "private",
}
// odinfmt: enable

get_path_from_string :: proc(t: Token) -> string {
	text := t.text
	return text[1:len(text) - 1]
}


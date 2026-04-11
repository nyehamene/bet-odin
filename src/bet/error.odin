package bet

import "core:os"

Error :: union #shared_nil {
	os.Error,
}

error_syntax :: proc {
	error_syntax_tokenizer,
	error_syntax_parser,
	error_syntax_module,
}

error_syntax_tokenizer :: proc(t: ^Tokenizer, pos: Pos, format: string, args: ..any) {
	assert(t != nil)
	error_syntax_context(t.ctx, pos, format, args = args)
}

error_syntax_parser :: proc(p: ^Parser, pos: Pos, format: string, args: ..any) {
	assert(p != nil)
	error_syntax_context(p.ctx, pos, format, args = args)
}

error_syntax_module :: proc(m: ^Module, pos: Pos, format: string, args: ..any) {
	assert(m != nil)
	error_syntax_context(m, pos, format, args = args)
}

error_syntax_context :: proc(m: ^Context, pos: Pos, format: string, args: ..any) {
	assert(m != nil)
	assert(m.error_syntax != nil)
	m->error_syntax(pos, format, args = args)
}


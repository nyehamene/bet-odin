package bet

Parser :: struct {
	tokenizer:  Tokenizer,
	prev_token: Token,
	curr_token: Token,
	module:     ^Module,
}

parse :: proc(p: ^Parser, module: ^Module) {

}


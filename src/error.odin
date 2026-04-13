package main

import "./bet"
import "base:runtime"
import "core:os"

Error :: union #shared_nil {
	Command_Error,
	Build_Error,
	bet.Error,
	os.Error,
	runtime.Allocator_Error,
}

Build_Error :: enum {
	None = 0,
	Parser_Error,
	Loader_Error,
}


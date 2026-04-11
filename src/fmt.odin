package main

import "core:fmt"
import "core:io"

Format_Context :: struct {
	stdout, stderr: io.Writer,
}

format_workspace :: proc(ctx: ^Format_Context, opt: Option_Workspace) {
	panic("tbd")
}

format_package :: proc(ctx: ^Format_Context, opt: Option_Package) {
	panic("tbd")
}

format_file :: proc(ctx: ^Format_Context, opt: Option_File) {
	panic("tbd")
}

format :: proc(ctx: ^Format_Context) {
	panic("tbd")
}


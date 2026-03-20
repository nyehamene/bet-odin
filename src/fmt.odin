package main

import "core:fmt"
import "core:io"

Format_Context :: struct {
	stdout, stderr: io.Writer,
}

format_workspace :: proc(ctx: ^Format_Context, opt: Option_Workspace) {
	fmt.wprintfln(ctx.stdout, "format workspace: %s", opt.path)
}

format_package :: proc(ctx: ^Format_Context, opt: Option_Package) {
	fmt.wprintfln(ctx.stdout, "format package: %s", opt.path)
}

format_file :: proc(ctx: ^Format_Context, opt: Option_File) {
	fmt.wprintfln(ctx.stdout, "format file: %s", opt.name)
}


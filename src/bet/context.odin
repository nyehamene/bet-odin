package bet

import "core:fmt"
import "core:io"

@(private)
Context :: struct {
	workspace:       ^Workspace,
	stderr, stdout:  io.Writer,
	error_syntax:    Error_Handler,
	filename:        string,
	name:            string,
	error_count:     int,
	allow_component: bool,
	variant:         union #shared_nil {
		^Module,
	},
}

Error_Handler :: #type proc(ctx: ^Context, pos: Pos, format: string, args: ..any)

error_handler :: proc(ctx: ^Context, pos: Pos, format: string, args: ..any) {
	assert(ctx != nil)

	ctx.error_count += 1
	fmt.wprintf(ctx.stderr, "%s (%d/%d) ", ctx.filename, pos.line, pos.column)
	fmt.wprintfln(ctx.stderr, format = format, args = args)
}


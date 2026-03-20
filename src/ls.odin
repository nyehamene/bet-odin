package main

import "core:fmt"

Language_Server_Context :: struct{}

language_server_start :: proc(ctx: ^Language_Server_Context, cmd: Command_LS) {
	fmt.println("language server not yet implemented")
}

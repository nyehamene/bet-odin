package bet

import "core:mem/virtual"

Workspace :: struct {
	arena:    virtual.Arena,
	version:  string,
	packages: [dynamic]^Package,
}

Package :: struct {
	modules:   [dynamic]^Module,
	entry:     [dynamic]^Ast_Stmt_Sequence,
	name:      string,
	version:   string,
}

Module :: struct {
	builtins: [dynamic]^Ast_Builtin,
	decls:    [dynamic]^Ast_Decl,
	entry:    [dynamic]^Ast_Stmt_Sequence,
	filename: string,
	name:     string,
	pkg:      ^Package,
}


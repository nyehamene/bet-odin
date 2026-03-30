package bet

Module :: struct {
	decls:          [dynamic]^Ast_Decl,
	entry:          [dynamic]^Ast_Stmt,
	filename:       string,
	qualified_name: string,
	pkg:            ^Package,
}


package bet

Module_Kind :: enum {
	Normal,
	Document,
	Descriptor_Package,
	Descriptor_Workspace,
}

Module :: struct {
	using _:        Context,
	kind:           Module_Kind,
	decls:          [dynamic]^Ast_Var,
	docs:           [dynamic]^Ast_Doc,
	stmts:          [dynamic]^Ast_Stmt,
	pkg:            ^Package,
}


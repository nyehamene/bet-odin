package bet

Module_Kind :: enum {
	Normal,
	Document,
	Descriptor_Package,
	Descriptor_Workspace,
}

Module :: struct {
	using _:   Context,
	kind:      Module_Kind,
	docs:      [dynamic]^Ast_Doc,
	imports:   [dynamic]^Ast_Import,
	includes:  [dynamic]^Ast_Include,
	requires:  [dynamic]^Ast_Require,
	api_decls: [dynamic]^Ast_Api_Decl,
	decls:     [dynamic]^Ast_Var,
	stmts:     [dynamic]^Ast_Stmt,
	pkg:       ^Package,
}


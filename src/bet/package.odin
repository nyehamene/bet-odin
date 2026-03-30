package bet

Package :: struct {
	modules:  [dynamic]^Module,
	entry:    [dynamic]^Ast_Stmt,
	filename: string,
	name:     string,
	version:  string,
}


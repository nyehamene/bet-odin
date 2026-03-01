package command

Option_File :: struct {
	name: string,
}

Option_Package :: struct {
	path: string,
}

Option_Workspace :: struct {
	path: string,
}

Option :: union {
	Option_File,
	Option_Package,
	Option_Workspace,
}


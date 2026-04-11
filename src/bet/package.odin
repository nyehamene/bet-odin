package bet

Package :: struct {
	modules:    [dynamic]^Module,
	descriptor: Maybe(^Module),
	path:       string,
	name:       string,
	version:    string,
	workspace:  ^Workspace,
}


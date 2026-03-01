package command

Build :: struct {
	option: Option,
}

Format :: struct {
	option: Option,
}

Language_Server :: struct {
	log_file_path: string,
}

Help :: struct {}

Version :: struct {}

Command :: union {
	Build,
	Format,
	Language_Server,
	Help,
	Version,
}


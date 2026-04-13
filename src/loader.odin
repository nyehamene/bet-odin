package main

import "base:runtime"
import "core:log"
import "core:os"
import "core:path/filepath"
import "core:strings"

Load_Proc :: proc(l: ^Loader, path: string) -> (string, bool)
List_Proc :: proc(l: ^Loader, path: string, loc := #caller_location) -> []string

Loader :: struct {
	load:    Load_Proc,
	list:    List_Proc,
	variant: union {
		^File_Loader,
		^Memory_Loader,
	},
}

File_Loader :: struct {
	using base: Loader,
	allocator:  runtime.Allocator,
}

Memory_Loader :: struct {
	using base:     Loader,
	allocator:      runtime.Allocator,
	loaded_sources: map[string]string,
	loaded_paths:   map[string][dynamic]string,
}

loader_init :: proc {
	loader_init_file,
	loader_init_memory,
}

loader_init_file :: proc(loader: ^File_Loader, alloc: runtime.Allocator) {
	assert(loader != nil)
	loader.allocator = alloc
	loader.variant = loader
	loader.load = load_from_file
	loader.list = list_from_file
}

loader_init_memory :: proc(loader: ^Memory_Loader, alloc: runtime.Allocator) {
	assert(loader != nil)
	loader.allocator = alloc
	loader.variant = loader
	loader.load = load_from_memory
	loader.list = list_from_memory
	// loader.loaded_paths = make_map(map[string][dynamic]string, loader.allocator)
	// loader.loaded_sources = make_map(map[string]string, loader.allocator)
}

loader_destroy_file :: proc(loader: ^File_Loader) {}

loader_destroy_memory :: proc(loader: ^Memory_Loader) {
	delete(loader.loaded_paths)
	delete(loader.loaded_sources)
}

list_from_memory :: proc(loader: ^Loader, path: string, loc := #caller_location) -> []string {
	assert(loader != nil)

	mem_loader := (^Memory_Loader)(loader)
	allocator := mem_loader.allocator

	files, ok := mem_loader.loaded_paths[path]
	if !ok do return nil

	return files[:]
}

list_from_file :: proc(loader: ^Loader, path: string, loc := #caller_location) -> []string {
	assert(loader != nil)

	// ensure loader is File_Loader
	file_loader := (^File_Loader)(loader)
	allocator := file_loader.allocator

	list, err := os.read_all_directory_by_path(path, context.temp_allocator)

	if err != nil {
		log.debug("an error occurred while reading directory", path, "error:", err)
		return nil
	}

	filenames := make_dynamic_array([dynamic]string, allocator, loc)
	for file in list {
		if file.type != .Regular do continue

		basename := filepath.base(file.name)
		if !is_source_file(basename) do continue

		filename := strings.clone(file.fullpath, allocator)
		append(&filenames, filename)
	}

	return filenames[:]
}

is_source_file :: proc(basename: string) -> bool {
	return(
		strings.ends_with(basename, ".bet") ||
		basename == "bet.package"
	)
}

load_from_file :: proc(loader: ^Loader, path: string) -> (string, bool) {
	assert(loader != nil)

	// ensure loader is File_Loader
	file_loader := (^File_Loader)(loader)
	allocator := file_loader.allocator

	bytes, err := os.read_entire_file_from_path(path, allocator)
	if err != nil {
		log.debug("an error occurred while reading file from path", path, "error:", err)
		return "", false
	}

	str := string(bytes)
	return str, true
}

load_from_memory :: proc(loader: ^Loader, path: string) -> (string, bool) {
	mem_loader := (^Memory_Loader)(loader)
	data, ok := mem_loader.loaded_sources[path]
	if !ok {
		return "", false
	}
	return data, true
}

add_source :: proc(loader: ^Memory_Loader, path, data: string) {
	assert(loader != nil)

	allocator := loader.allocator

	path := path
	data := data

	path = strings.clone(path, allocator)
	data = strings.clone(data, allocator)

	package_path := filepath.dir(path)
	module_name := filepath.base(path)

	loaded_path, ok := loader.loaded_paths[package_path]
	if !ok {
		module_names: [dynamic]string
		module_names.allocator = allocator
		loaded_path = module_names
	}

	append(&loaded_path, module_name)
	loader.loaded_paths[package_path] = loaded_path
	loader.loaded_sources[path] = data
}


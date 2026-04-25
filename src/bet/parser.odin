package bet

import "core:log"
import "core:path/filepath"

Parser :: struct {
	tokenizer:           Tokenizer,
	prev_token:          Token,
	curr_token:          Token,
	ctx:                 ^Context,
	skip_auto_semicolon: bool,
}

debug :: proc {
	debug_parser,
}

debug_parser :: proc(p: ^Parser, end := false, loc := #caller_location) {
	token := p.curr_token
	filename := p.ctx.filename
	filename = filepath.base(filename)
	label := "END  " if end else "START"
	log.debugf(
		"%s (%d/%d) %s [%v:%d] %v %q",
		filename,
		token.line,
		token.column,
		label,
		loc.procedure,
		loc.line,
		token.kind,
		token.text,
	)
}

parse_module :: proc(p: ^Parser, module: ^Module) -> bool {
	assert(p != nil)
	assert(module != nil)

	p.ctx = module
	p.tokenizer.ctx = module

	debug(p)
	defer debug(p, end = true)

	for p.curr_token.kind != .EOF {
		parse_stmt(p, module)
		expect_token(p, .Semicolon)
	}

	if module.error_count > 0 {
		return false
	}
	return true
}

parse_decl :: proc(p: ^Parser, module: ^Module) {
	assert(p != nil)
	assert(module != nil)

	ident := expect_token(p, .Ident)
	expect_token(p, .Colon)

	debug(p)
	defer debug(p, end = true)

	#partial switch p.curr_token.kind {
	case .String, .String_Line:
		doc := parse_doc(p, ident)
		append(&module.docs, doc)

	case .Public, .Private:
		api := parse_api(p, ident)
		append(&module.api_decls, api)

	case:
		parse_var(p, module, ident)
	}
}

parse_work :: proc(p: ^Parser, module: ^Module) -> bool {
	debug(p)
	defer debug(p, end = true)
	return parse_module(p, module)
}

parse_package :: proc(p: ^Parser, module: ^Module) -> bool {
	debug(p)
	defer debug(p, end = true)
	return parse_module(p, module)
}

parse_var :: proc(p: ^Parser, m: ^Module, ident: Token) {
	assert(p != nil)
	assert(ident.kind == .Ident)
	assert(p.ctx != nil)

	work := p.ctx.workspace
	assert(work != nil)

	debug(p)
	defer debug(p, end = true)

	type: Ast_Type = nil

	if !peek_token(p, .Colon) && !peek_token(p, .Assign) {
		type = parse_type(p)

		if peek_token(p, .Semicolon) || peek_token(p, .EOF) {
			pos := ident.pos

			var_ident := ast_new(work, pos, Ast_Ident)
			var_ident.token = ident

			var := ast_new(work, pos, Ast_Var_Mut)
			var.ident = var_ident
			var.type = type
			append(&m.decls, var)
			return
		}
	}

	parse_var_initr(p, m, ident, type)
}

parse_var_initr :: proc(p: ^Parser, m: ^Module, ident: Token, var_type: Ast_Type) {
	assert(p != nil)
	assert(m != nil)
	assert(ident.kind == .Ident)

	work := p.ctx.workspace
	assert(work != nil)

	debug(p)
	defer debug(p, end = true)

	pos := ident.pos
	var_ident := ast_new(work, pos, Ast_Ident)
	var_ident.token = ident

	append_import :: proc(m: ^Module, p: ^Parser, ident: ^Ast_Ident, type: Ast_Type) {
		pos := ident.pos
		imp := ast_new(p.ctx.workspace, pos, Ast_Import)
		imp.type = type
		imp.ident = ident

		expect_token(p, .Import)
		expect_token(p, .Paren_Open)
		path := expect_token(p, .String)
		expect_token(p, .Paren_Close)

		imp.path = path
		append(&m.imports, imp)
	}

	append_var :: proc($T: typeid, m: ^Module, p: ^Parser, ident: ^Ast_Ident, type: Ast_Type) {
		pos := ident.pos
		var := ast_new(p.ctx.workspace, pos, T)
		var.ident = ident
		var.type = type
		var.expr = parse_expr(p)
		append(&m.decls, var)
	}

	#partial switch p.curr_token.kind {
	case .Colon:
		advance_token(p)
		if peek_token(p, .Import) {
			append_import(m, p, var_ident, var_type)
			break
		}
		append_var(Ast_Var_Immut, m, p, var_ident, var_type)

	case .Assign:
		advance_token(p)
		if peek_token(p, .Import) {
			append_import(m, p, var_ident, var_type)
			break
		}
		append_var(Ast_Var_Mut, m, p, var_ident, var_type)

	case:
		debug(p)
		panic("unreachable")
	}
}

parse_doc :: proc(p: ^Parser, ident: Token) -> ^Ast_Doc {
	assert(p != nil)
	assert(p.ctx != nil)
	assert(ident.kind == .Ident)

	work := p.ctx.workspace
	assert(work != nil)

	debug(p)
	defer debug(p, end = true)

	doc := ast_new(work, ident.pos, Ast_Doc)
	doc.ident = ast_new(work, ident.pos, Ast_Ident)
	doc.ident.token = ident
	doc.text = ast_new(work, ident.pos, Ast_Literal_Sequence)
	doc.text.literals.allocator = ast_allocator(work)

	#partial switch p.curr_token.kind {
	case .String:
		str := advance_token(p)
		text := ast_new(work, str.pos, Ast_Literal)
		text.token = str
		append(&doc.text.literals, text)

	case .String_Line:
		str := advance_token(p)
		text := ast_new(work, str.pos, Ast_Literal)
		text.token = str
		append(&doc.text.literals, text)

		for allow_token(p, .String_Line) {
			str = p.prev_token
			text = ast_new(work, str.pos, Ast_Literal)
			text.token = str
			append(&doc.text.literals, text)
		}
	case:
		token := p.curr_token
		error_syntax(p, token.pos, "expected documentation string, got %q", token.text)
		advance_token(p)
	}

	return doc
}

parse_var_type :: proc(p: ^Parser) -> Ast_Type {
	pos := p.curr_token.pos
	expect_token(p, .Colon)
	if peek_token(p, .Assign) || peek_token(p, .Colon) {
		return nil
	}
	return parse_type(p)
}

parse_type :: proc(p: ^Parser) -> Ast_Type {
	debug(p)
	defer debug(p, end = true)

	// odinfmt: disable
	#partial switch p.curr_token.kind {
	case .Import:       advance_token(p);
		                return Ast_Type_Builtin.Import
	case .Bracket_Open: return parse_type_slice(p)
	case .Map:          return parse_type_map(p)
	case:               return parse_qual_ident(p)
	}
	// odinfmt: enable
}

parse_type_slice :: proc(p: ^Parser) -> ^Ast_Type_Slice {
	debug(p)
	defer debug(p, end = true)

	pos := p.curr_token.pos
	type := ast_new(p.ctx.workspace, pos, Ast_Type_Slice)
	expect_token(p, .Bracket_Open)
	expect_token(p, .Bracket_Close)
	type.item_type = parse_type(p)
	return type
}

parse_type_map :: proc(p: ^Parser) -> ^Ast_Type_Map {
	debug(p)
	defer debug(p, end = true)

	kw := expect_token(p, .Map)
	type := ast_new(p.ctx.workspace, kw.pos, Ast_Type_Map)

	expect_token(p, .Bracket_Open)
	type.key_type = parse_type(p)

	expect_token(p, .Bracket_Close)
	type.value_type = parse_type(p)
	return type
}

parse_expr :: proc(p: ^Parser) -> ^Ast_Expr {
	assert(p != nil)

	debug(p)
	defer debug(p, end = true)

	// odinfmt: disable
	#partial switch p.curr_token.kind {
	case .Enum:      return parse_enum_expr(p)
	case .Component: return parse_component(p)
	case .Css:       return parse_css(p)

	case .Paren_Open:
		open := advance_token(p)

		#partial switch p.curr_token.kind {
		case .If:   return parse_if_expr(p, open)
		case .Cond: return parse_cond_expr(p, open)
		case:       return parse_call(p, open)
		}

	case: return parse_member_access(p)
	}
	// odinfmt: enable
}

parse_primary_expr :: proc(p: ^Parser) -> ^Ast_Expr {
	debug(p)
	defer debug(p, end = true)

	token := p.curr_token
	pos := token.pos

	#partial switch token.kind {
	case .String,
	     .String_Template,
	     .True,
	     .False,
	     .Number,
	     .Number_Real,
	     .Number_Bin,
	     .Number_Hex,
	     .Number_Oct,
	     .Size,
	     .Color_Hex,
	     .Current_Color,
	     .Keyword:
		advance_token(p)

	case .String_Line, .String_Line_Template:
		advance_token(p)

		lines: [dynamic]^Ast_Literal
		lines.allocator = ast_allocator(p.ctx.workspace)
		line := ast_new(p.ctx.workspace, pos, Ast_Literal)
		line.token = token
		append(&lines, line)

		for allow_token(p, .String_Line) || allow_token(p, .String_Line_Template) {
			line = ast_new(p.ctx.workspace, pos, Ast_Literal)
			line.token = p.prev_token
			append(&lines, line)
		}

	case .Ident_Dash:
		advance_token(p)

	case .Ident:
		return parse_ident(p)

	case .Bracket_Open:
		return parse_slice_literal(p)

	case .Map:
		return parse_map_literal(p)

	case:
		advance_token(p)
		error_syntax(p, pos, "expected expression, got %q", token.text)
	}

	lit := ast_new(p.ctx.workspace, pos, Ast_Literal)
	lit.token = token
	return lit
}

parse_ident :: proc(p: ^Parser) -> ^Ast_Ident {
	debug(p)
	defer debug(p, end = true)

	token := expect_token(p, .Ident)
	ident := ast_new(p.ctx.workspace, token.pos, Ast_Ident)
	ident.token = token
	return ident
}

parse_qual_ident :: proc(p: ^Parser) -> ^Ast_Ident {
	debug(p)
	defer debug(p, end = true)

	pos := p.curr_token.pos
	ident := parse_ident(p)

	if allow_token(p, .Dot) {
		member := expect_token(p, .Ident)

		qualifiers: [dynamic]^Token
		qualifiers.allocator = ast_allocator(p.ctx.workspace)
		append(&qualifiers, &ident.token)

		for allow_token(p, .Dot) {
			rhs := expect_token(p, .Ident)
			append(&qualifiers, &member)
			member = rhs
		}

		ident.token = member
		ident.qualifiers = qualifiers
	}

	return ident
}

parse_member_access :: proc(p: ^Parser) -> ^Ast_Expr {
	debug(p)
	defer debug(p, end = true)
	expr := parse_primary_expr(p)

	if allow_token(p, .Dot) {
		access := ast_new(p.ctx.workspace, expr.pos, Ast_Member_Access)
		access.objects.allocator = ast_allocator(p.ctx.workspace)
		append(&access.objects, expr)

		member := parse_primary_expr(p)
		for allow_token(p, .Dot) {
			expr := parse_primary_expr(p)
			append(&access.objects, member)
			member = expr
		}

		access.member = member
		expr = access
	}

	return expr
}

parse_if_expr :: proc(p: ^Parser, open: Token) -> ^Ast_If_Expr {
	assert(open.kind == .Paren_Open)

	debug(p)
	defer debug(p, end = true)
	expr := ast_new(p.ctx.workspace, open.pos, Ast_If_Expr)

	expect_token(p, .If)
	expr.cond_expr = parse_expr(p)
	expr.then_expr = parse_expr(p)

	if !peek_token(p, .Paren_Close) {
		expr.else_expr = parse_expr(p)
	}
	expect_token(p, .Paren_Close)

	return expr
}

parse_cond_expr :: proc(p: ^Parser, open: Token) -> ^Ast_Cond_Expr {
	assert(open.kind == .Paren_Open)

	debug(p)
	defer debug(p, end = true)

	expr := ast_new(p.ctx.workspace, open.pos, Ast_Cond_Expr)
	expr.branches.allocator = ast_allocator(p.ctx.workspace)
	expr.selector = parse_expr(p)

	branch := parse_cond_expr_case(p)
	append(&expr.branches, branch)

	for !peek_token(p, .Paren_Close) && !peek_token(p, .EOF) {
		branch = parse_cond_expr_case(p)
		append(&expr.branches, branch)
	}
	expect_token(p, .Paren_Close)

	return expr
}

parse_cond_expr_case :: proc(p: ^Parser) -> ^Ast_Cond_Expr_Branch {
	selector := parse_primary_expr(p)
	branch := ast_new(p.ctx.workspace, selector.pos, Ast_Cond_Expr_Branch)
	branch.expr = parse_expr(p)
	return branch
}

parse_enum_expr :: proc(p: ^Parser) -> ^Ast_Enum_Literal {
	assert(p != nil)

	debug(p)
	defer debug(p, end = true)

	kw := expect_token(p, .Enum)
	lit := ast_new(p.ctx.workspace, kw.pos, Ast_Enum_Literal)

	expect_token(p, .Brace_Open)
	if !peek_token(p, .Brace_Close) {
		lit.members = parse_enum_members(p)
	}

	expect_token(p, .Brace_Close)
	return lit
}

parse_enum_members :: proc(p: ^Parser) -> [dynamic]^Ast_Expr {
	debug(p)
	defer debug(p, end = true)

	members: [dynamic]^Ast_Expr
	members.allocator = ast_allocator(p.ctx.workspace)

	member := parse_primary_expr(p)
	append(&members, member)

	for allow_token(p, .Semicolon) {
		if peek_token(p, .Brace_Close) {
			break
		}
		member := parse_primary_expr(p)
		append(&members, member)
	}
	return members
}

parse_call :: proc(p: ^Parser, open: Token) -> ^Ast_Call {
	assert(open.kind == .Paren_Open)

	debug(p)
	defer debug(p, end = true)

	call := ast_new(p.ctx.workspace, open.pos, Ast_Call)
	call.callee = parse_member_access(p)

	if !peek_token(p, .Paren_Close) {
		call.arguments = parse_arg_list(p)
	}

	expect_token(p, .Paren_Close)
	return call
}

parse_arg_list :: proc(p: ^Parser) -> [dynamic]^Ast_Call_Arg {
	debug(p)
	defer debug(p, end = true)

	list: [dynamic]^Ast_Call_Arg
	list.allocator = ast_allocator(p.ctx.workspace)

	arg := parse_call_arg(p)
	append(&list, arg)
	for allow_token(p, .Comma) {
		arg = parse_call_arg(p)
		append(&list, arg)
	}
	return list
}

parse_call_arg :: proc(p: ^Parser) -> ^Ast_Call_Arg {
	debug(p)
	defer debug(p, end = true)

	pos := p.curr_token.pos
	arg := ast_new(p.ctx.workspace, pos, Ast_Call_Arg)

	if peek_token(p, .Ident) {
		ident := advance_token(p)
		if !allow_token(p, .Assign) {
			// positional
			value := ast_new(p.ctx.workspace, pos, Ast_Ident)
			value.token = ident
			arg.value = value
			return arg
		}
		// named arg
		arg.ident = ident
	}

	arg.value = parse_expr(p)
	return arg
}

parse_expr_list :: proc(p: ^Parser) -> [dynamic]^Ast_Expr {
	debug(p)
	defer debug(p, end = true)

	list: [dynamic]^Ast_Expr
	list.allocator = ast_allocator(p.ctx.workspace)
	expr := parse_expr(p)

	append(&list, expr)
	for allow_token(p, .Comma) {
		if peek_token(p, .Paren_Close) {
			break
		}
		if peek_token(p, .Brace_Close) {
			break
		}
		expr = parse_expr(p)
		append(&list, expr)
	}

	return list
}

parse_slice_literal :: proc(p: ^Parser) -> ^Ast_Literal_Slice {
	debug(p)
	defer debug(p, end = true)

	type := parse_type_slice(p)

	lit := ast_new(p.ctx.workspace, type.pos, Ast_Literal_Slice)
	lit.type = type

	expect_token(p, .Brace_Open)
	if !peek_token(p, .Brace_Close) {
		lit.values = parse_expr_list(p)
	}

	expect_token(p, .Brace_Close)
	return lit
}

parse_map_literal :: proc(p: ^Parser) -> ^Ast_Literal_Map {
	debug(p)
	defer debug(p, end = true)

	pos := p.curr_token.pos

	lit := ast_new(p.ctx.workspace, pos, Ast_Literal_Map)
	lit.type = parse_type_map(p)

	expect_token(p, .Brace_Open)
	if !peek_token(p, .Brace_Close) {
		keys, vals := parse_map_entry_list(p)
		lit.keys = keys
		lit.values = vals
	}

	expect_token(p, .Brace_Close)
	return lit
}

parse_map_entry_list :: proc(p: ^Parser) -> ([dynamic]^Ast_Expr, [dynamic]^Ast_Expr) {
	keys, vals: [dynamic]^Ast_Expr
	keys.allocator = ast_allocator(p.ctx.workspace)
	vals.allocator = ast_allocator(p.ctx.workspace)

	key, val := parse_map_entry(p)
	append(&keys, key)
	append(&vals, val)

	for allow_token(p, .Comma) {
		if peek_token(p, .Brace_Close) {
			break
		}
		key, val = parse_map_entry(p)
		append(&keys, key)
		append(&vals, val)
	}

	return keys, vals
}

parse_map_entry :: proc(p: ^Parser) -> (^Ast_Expr, ^Ast_Expr) {
	key := parse_expr(p)
	expect_token(p, .Assign)
	val := parse_expr(p)
	return key, val
}

parse_component :: proc(p: ^Parser) -> ^Ast_Component_Literal {
	debug(p)
	defer debug(p, end = true)

	pos := p.curr_token.pos
	lit := ast_new(p.ctx.workspace, pos, Ast_Component_Literal)
	lit.fields.allocator = ast_allocator(p.ctx.workspace)
	lit.elements.allocator = ast_allocator(p.ctx.workspace)

	expect_token(p, .Component)
	expect_token(p, .Brace_Open)

	for peek_token(p, .Ident) {
		field := parse_field(p)
		append(&lit.fields, field)
		expect_token(p, .Semicolon)
	}

	if peek_token(p, .Paren_Open) {
		lit.elements = parse_component_body(p)
	}

	expect_token(p, .Brace_Close)
	return lit
}

parse_component_body :: proc(p: ^Parser) -> [dynamic]^Ast_Element {
	debug(p)
	defer debug(p, end = true)

	skip_semicolon := p.skip_auto_semicolon
	p.skip_auto_semicolon = true
	defer p.skip_auto_semicolon = skip_semicolon

	elements: [dynamic]^Ast_Element
	elements.allocator = ast_allocator(p.ctx.workspace)

	for p.curr_token.kind != .EOF {
		if p.curr_token.kind == .Brace_Close do break
		element := parse_element(p)
		append(&elements, element)
	}

	return elements
}

parse_field :: proc(p: ^Parser) -> ^Ast_Field {
	debug(p)
	defer debug(p, end = true)

	ident := expect_token(p, .Ident)
	expect_token(p, .Colon)

	field_type: Ast_Type = nil

	if !peek_token(p, .Colon) && !peek_token(p, .Assign) {
		field_type = parse_type(p)
	}

	return parse_field_initr(p, ident, field_type)
}

parse_field_initr :: proc(p: ^Parser, field_ident: Token, field_type: Ast_Type) -> ^Ast_Field {
	debug(p)
	defer debug(p, end = true)

	pos := field_ident.pos
	field: ^Ast_Field

	ident := ast_new(p.ctx.workspace, pos, Ast_Ident)
	ident.token = field_ident

	create_field :: proc($T: typeid, p: ^Parser, ident: ^Ast_Ident, type: Ast_Type) -> ^T {
		pos := ident.pos
		field := ast_new(p.ctx.workspace, pos, T)
		field.ident = ident
		field.type = type
		return field
	}

	create_field_initr :: proc($T: typeid, p: ^Parser, ident: ^Ast_Ident, type: Ast_Type) -> ^T {
		field := create_field(T, p, ident, type)
		field.default_value = parse_expr(p)
		return field
	}

	#partial switch p.curr_token.kind {
	case .Colon:
		advance_token(p)
		field = create_field_initr(Ast_Field_Immut, p, ident, field_type)
	case .Assign:
		advance_token(p)
		field = create_field_initr(Ast_Field_Mut, p, ident, field_type)
	case:
		field = create_field(Ast_Field_Mut, p, ident, field_type)
	}

	if peek_token(p, .Quote) {
		field.tag = parse_field_tag(p)
	}

	return field
}

parse_field_value :: proc(p: ^Parser) -> ^Ast_Expr {
	debug(p)
	defer debug(p, end = true)
	return parse_expr(p)
}

parse_field_tag :: proc(p: ^Parser) -> ^Ast_Tag {
	debug(p)
	defer debug(p, end = true)
	return parse_tag(p)
}

parse_basic_expr :: proc(p: ^Parser) -> ^Ast_Expr {
	debug(p)
	defer debug(p, end = true)
	return parse_expr(p)
}

parse_element :: proc(p: ^Parser) -> ^Ast_Element {
	debug(p)
	defer debug(p, end = true)

	#partial switch p.curr_token.kind {
	case .String, .String_Template:
		return parse_string_element(p)

	case .String_Line, .String_Line_Template:
		return parse_string_line_element(p)

	case .Paren_Open:
		open := advance_token(p)

		// odinfmt: disable
		#partial switch p.curr_token.kind {
		case .If:    return parse_if_element(p, open)
		case .Cond:  return parse_cond_element(p, open)
		case:        return parse_component_element(p, open)
		}
		// odinfmt: enable

	case:
		token := advance_token(p)
		error_syntax(p, token.pos, "expected element, got %q %v", token.text, token.kind)
		advance_token(p)
	}

	return nil
}

parse_string_element :: proc(p: ^Parser) -> ^Ast_String_Element {
	debug(p)
	defer debug(p, end = true)

	str := advance_token(p)
	assert(str.kind == .String || str.kind == .String_Template)

	elem := ast_new(p.ctx.workspace, str.pos, Ast_String_Element)
	elem.text = ast_new(p.ctx.workspace, str.pos, Ast_Literal_Sequence)
	elem.text.literals.allocator = ast_allocator(p.ctx.workspace)

	lit := ast_new(p.ctx.workspace, str.pos, Ast_Literal)
	lit.token = str

	append(&elem.text.literals, lit)
	return elem
}

parse_string_line_element :: proc(p: ^Parser) -> ^Ast_String_Element {
	debug(p)
	defer debug(p, end = true)

	line := advance_token(p)
	assert(line.kind == .String_Line || line.kind == .String_Line_Template)

	elem := ast_new(p.ctx.workspace, line.pos, Ast_String_Element)
	elem.text = ast_new(p.ctx.workspace, line.pos, Ast_Literal_Sequence)
	elem.text.literals.allocator = ast_allocator(p.ctx.workspace)

	lit := ast_new(p.ctx.workspace, line.pos, Ast_Literal)
	lit.token = line
	append(&elem.text.literals, lit)

	for allow_token(p, .String_Line) || allow_token(p, .String_Line_Template) {
		line = p.prev_token
		lit = ast_new(p.ctx.workspace, line.pos, Ast_Literal)
		lit.token = line
		append(&elem.text.literals, lit)
	}

	return elem
}

parse_cond_element_case :: proc(p: ^Parser) -> ^Ast_Cond_Element_Branch {
	debug(p)
	defer debug(p, end = true)

	pos := p.curr_token.pos
	branch := ast_new(p.ctx.workspace, pos, Ast_Cond_Element_Branch)
	branch.selector = parse_basic_expr(p)
	branch.branch = parse_element(p)
	return branch
}

parse_cond_element :: proc(p: ^Parser, open: Token) -> ^Ast_Cond_Element {
	debug(p)
	defer debug(p, end = true)

	elem := ast_new(p.ctx.workspace, open.pos, Ast_Cond_Element)
	elem.branches.allocator = ast_allocator(p.ctx.workspace)

	expect_token(p, .Cond)
	elem.cond_expr = parse_expr(p)

	branch := parse_cond_element_case(p)
	append(&elem.branches, branch)

	for !peek_token(p, .Paren_Close) && !peek_token(p, .EOF) {
		branch = parse_cond_element_case(p)
		append(&elem.branches, branch)
	}

	expect_token(p, .Paren_Close)
	return elem
}

parse_if_element :: proc(p: ^Parser, open: Token) -> ^Ast_If_Element {
	elem := ast_new(p.ctx.workspace, open.pos, Ast_If_Element)

	expect_token(p, .If)
	elem.cond_expr = parse_expr(p)
	elem.then_element = parse_element(p)

	if !peek_token(p, .Paren_Close) {
		elem.else_element = parse_element(p)
	}

	expect_token(p, .Paren_Close)
	return elem
}

parse_component_tag :: proc(p: ^Parser) -> ^Ast_Expr {
	debug(p)
	defer debug(p, end = true)

	if peek_token(p, .Keyword) {
		return parse_primary_expr(p)
	}
	return parse_qual_ident(p)
}

parse_element_model :: proc(p: ^Parser) -> ^Ast_Ident {
	expect_token(p, .Bracket_Open)
	tag := parse_qual_ident(p)
	expect_token(p, .Bracket_Close)
	return tag
}

parse_attribute_value :: proc(p: ^Parser) -> ^Ast_Expr {
	debug(p)
	defer debug(p, end = true)

	return parse_field_value(p)
}

parse_attribute_key :: proc(p: ^Parser) -> ^Ast_Attribute_Key {
	debug(p)
	defer debug(p, end = true)

	token := p.curr_token

	#partial switch token.kind {
	case .String:
		str := advance_token(p)
		lit := ast_new(p.ctx.workspace, str.pos, Ast_Attribute_Key_String)
		lit.token = str
		return lit

	case .Ident_Dash:
		return parse_attribute_key_ident(p, .Ident_Dash)

	case .Ident:
		ident := parse_attribute_key_ident(p, .Ident)
		return ident
	}

	error_syntax(p, token.pos, "expected attribute key, got %q", token.text)
	advance_token(p)
	return nil
}

parse_attribute_key_ident :: proc(p: ^Parser, kind: Token_Kind) -> ^Ast_Attribute_Key_Ident {
	assert(kind == .Ident || kind == .Ident_Dash)
	token := expect_token(p, kind)
	ident := ast_new(p.ctx.workspace, token.pos, Ast_Attribute_Key_Ident)
	ident.token = token
	return ident
}

parse_attribute :: proc(p: ^Parser) -> ^Ast_Element_Attribute {
	debug(p)
	defer debug(p, end = true)

	pos := p.curr_token.pos
	attr := ast_new(p.ctx.workspace, pos, Ast_Element_Attribute)
	attr.key = parse_attribute_key(p)

	if allow_token(p, .Colon) {
		attr.value = parse_attribute_value(p)
	}

	return attr
}

parse_attribute_group :: proc(
	p: ^Parser,
	elem_selector: Maybe(^Ast_Ident),
) -> ^Ast_Element_Attribute_List {
	debug(p)
	defer debug(p, end = true)

	attr_list := ast_new(p.ctx.workspace, p.curr_token.pos, Ast_Element_Attribute_List)
	attr_list.elem_selector = elem_selector
	attr_list.attributes.allocator = ast_allocator(p.ctx.workspace)

	expect_token(p, .Brace_Open)
	for !peek_token(p, .Brace_Close) && !peek_token(p, .EOF) {
		attr := parse_attribute(p)
		append(&attr_list.attributes, attr)
		allow_token(p, .Comma)
	}

	expect_token(p, .Brace_Close)
	return attr_list
}

parse_component_element :: proc(p: ^Parser, open: Token) -> ^Ast_Component_Element {
	debug(p)
	defer debug(p, end = true)

	elem := ast_new(p.ctx.workspace, open.pos, Ast_Component_Element)
	elem.attributes.allocator = ast_allocator(p.ctx.workspace)
	elem.children.allocator = ast_allocator(p.ctx.workspace)
	elem.inline_styles.allocator = ast_allocator(p.ctx.workspace)

	elem.tag = parse_component_tag(p)

	if allow_token(p, .Bracket_Open) {
		elem.model = parse_expr(p)
		expect_token(p, .Bracket_Close)
	}

	// children
	for !peek_token(p, .Paren_Close) && !peek_token(p, .EOF) {
		parse_child(p, elem)
	}

	expect_token(p, .Paren_Close)
	return elem
}

parse_child :: proc(p: ^Parser, elem: ^Ast_Component_Element) {
	assert(elem != nil)

	debug(p)
	defer debug(p, end = true)

	parse_child_attribute_group :: proc(
		p: ^Parser,
		elem: ^Ast_Component_Element,
		sel: Maybe(^Ast_Ident),
	) {
		attr_list := parse_attribute_group(p, sel)
		append(&elem.attributes, attr_list)
	}

	parse_child_inline_css :: proc(
		p: ^Parser,
		elem: ^Ast_Component_Element,
		sel: Maybe(^Ast_Ident),
	) {
		css_rule := parse_inline_css(p, sel)
		append(&elem.inline_styles, css_rule)
	}

	#partial switch p.curr_token.kind {
	case .At:
		advance_token(p)
		sel := parse_elem_selector(p)
		if peek_token(p, .Css) {
			parse_child_inline_css(p, elem, sel)
		} else {
			parse_child_attribute_group(p, elem, sel)
		}

	case .Brace_Open:
		parse_child_attribute_group(p, elem, nil)

	case .Css:
		parse_child_inline_css(p, elem, nil)

	case:
		child := parse_element(p)
		append(&elem.children, child)
	}
}

parse_css :: proc(p: ^Parser) -> ^Ast_Css_Rule {
	debug(p)
	defer debug(p, end = true)

	kw := expect_token(p, .Css)
	rule := ast_new(p.ctx.workspace, kw.pos, Ast_Css_Rule)
	rule.parameters.allocator = ast_allocator(p.ctx.workspace)
	rule.properties.allocator = ast_allocator(p.ctx.workspace)
	rule.nested_rules.allocator = ast_allocator(p.ctx.workspace)

	if allow_token(p, .Paren_Open) {
		if !peek_token(p, .Paren_Close) {
			param := parse_css_parameter(p)
			append(&rule.parameters, param)
			for allow_token(p, .Comma) {
				if peek_token(p, .Paren_Close) do break
				param = parse_css_parameter(p)
				append(&rule.parameters, param)
			}
		}
		expect_token(p, .Paren_Close)
	}

	parse_css_block(p, rule)
	return rule
}

parse_css_block :: proc(p: ^Parser, rule: ^Ast_Css_Rule) {
	debug(p)
	defer debug(p, end = true)

	expect_token(p, .Brace_Open)

	property: for p.curr_token.kind != .EOF {
		#partial switch p.curr_token.kind {
		case .Brace_Close:
			break property
		case .Ident_Dash, .Ident:
			parse_css_property(p, rule)
		case:
			error_syntax(p, p.curr_token.pos, "expected CSS rule, got %q", p.curr_token.text)
			advance_token(p)
		}
		expect_token(p, .Semicolon)
	}

	expect_token(p, .Brace_Close)
}

parse_elem_selector :: proc(p: ^Parser) -> ^Ast_Ident {
	debug(p)
	defer debug(p, end = true)
	return parse_qual_ident(p)
}

parse_pseudo_selector :: proc(p: ^Parser) -> ^Ast_Pseudo_Selector {
	debug(p)
	defer debug(p, end = true)

	pos := p.curr_token.pos

	#partial switch p.curr_token.kind {
	case .Colon:
		advance_token(p)
		is_double_colon := false
		if peek_token(p, .Colon) {
			advance_token(p)
			is_double_colon = true
		}

		sel := ast_new(p.ctx.workspace, pos, Ast_Pseudo_Selector)
		sel.is_double_colon = is_double_colon
		sel.expr = parse_ident(p)
		return sel

	case .String:
		str := advance_token(p)
		sel := ast_new(p.ctx.workspace, pos, Ast_Pseudo_Selector)
		sel.is_double_colon = false
		lit := ast_new(p.ctx.workspace, str.pos, Ast_Literal)
		lit.token = str
		sel.expr = lit
		return sel
	}

	error_syntax(p, pos, "expected pseudo selector, got %q", p.curr_token.text)
	advance_token(p)
	return nil
}

parse_pseudo_selector_group :: proc(p: ^Parser) -> ^Ast_Pseudo_Selector_Group {
	pos := p.curr_token.pos
	group := ast_new(p.ctx.workspace, pos, Ast_Pseudo_Selector_Group)
	group.selectors.allocator = ast_allocator(p.ctx.workspace)

	expect_token(p, .Bracket_Open)

	sel := parse_pseudo_selector(p)
	append(&group.selectors, sel)

	for allow_token(p, .Comma) {
		if peek_token(p, .Bracket_Close) {
			break
		}
		sel = parse_pseudo_selector(p)
		append(&group.selectors, sel)
	}

	expect_token(p, .Bracket_Close)
	return group
}

parse_inline_css :: proc(p: ^Parser, elem_selector: Maybe(^Ast_Ident)) -> ^Ast_Css_Rule {
	debug(p)
	defer debug(p)

	pos := p.curr_token.pos
	rule := ast_new(p.ctx.workspace, pos, Ast_Css_Rule)
	rule.elem_selector = elem_selector
	rule.parameters.allocator = ast_allocator(p.ctx.workspace)
	rule.properties.allocator = ast_allocator(p.ctx.workspace)
	rule.nested_rules.allocator = ast_allocator(p.ctx.workspace)

	expect_token(p, .Css)

	if peek_token(p, .Bracket_Open) {
		rule.pseudo_selector_group = parse_pseudo_selector_group(p)
	}

	parse_css_block(p, rule)
	return rule
}

parse_css_parameter :: proc(p: ^Parser) -> ^Ast_Css_Parameter {
	debug(p)
	defer debug(p, end = true)

	pos := p.curr_token.pos
	param := ast_new(p.ctx.workspace, pos, Ast_Css_Parameter)

	ident := expect_token(p, .Ident)
	expect_token(p, .Colon)

	param.ident = ast_new(p.ctx.workspace, ident.pos, Ast_Ident)
	param.ident.token = ident

	if !peek_token(p, .Assign) {
		param.type = parse_type(p)
	}

	if allow_token(p, .Assign) {
		param.default_value = parse_primary_expr(p)
	}

	if peek_token(p, .Quote) {
		param.tag = parse_css_parameter_tag(p)
	}

	return param
}

parse_css_parameter_tag :: proc(p: ^Parser) -> ^Ast_Css_Parameter_Tag {
	debug(p)
	defer debug(p, end = true)
	call := parse_field_tag(p)
	tag := (^Ast_Css_Parameter_Tag)(call)
	return tag
}

parse_css_property :: proc(p: ^Parser, rule: ^Ast_Css_Rule) {
	debug(p)
	defer debug(p, end = true)

	pos := p.curr_token.pos
	prop := ast_new(p.ctx.workspace, pos, Ast_Css_Property)

	#partial switch p.curr_token.kind {
	case .Ident_Dash:
		ident := expect_token(p, .Ident_Dash)
		prop.ident = ast_new(p.ctx.workspace, ident.pos, Ast_Ident)
		prop.ident.token = ident
	case:
		ident := expect_token(p, .Ident)
		prop.ident = ast_new(p.ctx.workspace, ident.pos, Ast_Ident)
		prop.ident.token = ident
	}

	expect_token(p, .Colon)
	prop.value = parse_css_value_list(p)

	if allow_token(p, .Bang) {
		expect_token(p, .Important)
		prop.is_important = true
	}

	append(&rule.properties, prop)
}

parse_css_value_list :: proc(p: ^Parser) -> ^Ast_Expr {
	debug(p)
	defer debug(p, end = true)
	pos := p.curr_token.pos
	group := ast_new(p.ctx.workspace, pos, Ast_Css_Value_Group)
	group.terms.allocator = ast_allocator(p.ctx.workspace)
	group.separator = .Space

	item := parse_css_value_slash(p)
	append(&group.terms, item)

	for is_css_value_start(p.curr_token.kind) {
		item = parse_css_value_slash(p)
		append(&group.terms, item)
	}

	if len(group.terms) == 1 {
		return group.terms[0]
	}
	return group
}

parse_css_value_slash :: proc(p: ^Parser) -> ^Ast_Expr {
	debug(p)
	defer debug(p, end = true)
	pos := p.curr_token.pos
	group := ast_new(p.ctx.workspace, pos, Ast_Css_Value_Group)
	group.terms.allocator = ast_allocator(p.ctx.workspace)
	group.separator = .Slash

	item := parse_css_value_comma(p)
	append(&group.terms, item)

	for allow_token(p, .Slash_F) {
		item = parse_css_value_comma(p)
		append(&group.terms, item)
	}

	if len(group.terms) == 1 {
		return group.terms[0]
	}
	return group
}

parse_css_value_comma :: proc(p: ^Parser) -> ^Ast_Expr {
	debug(p)
	defer debug(p, end = true)
	pos := p.curr_token.pos
	group := ast_new(p.ctx.workspace, pos, Ast_Css_Value_Group)
	group.terms.allocator = ast_allocator(p.ctx.workspace)
	group.separator = .Comma

	item := parse_css_call(p)
	append(&group.terms, item)

	for allow_token(p, .Comma) {
		item = parse_css_call(p)
		append(&group.terms, item)
	}

	if len(group.terms) == 1 {
		return group.terms[0]
	}
	return group
}

parse_css_call :: proc(p: ^Parser) -> ^Ast_Expr {
	debug(p)
	defer debug(p, end = true)
	token := p.curr_token
	primary := parse_css_primary_expr(p)

	if p.curr_token.kind == .Paren_Open {
		pos := token.pos
		call := ast_new(p.ctx.workspace, pos, Ast_Css_Call)
		call.callee = primary

		expect_token(p, .Paren_Open)
		call.value = parse_css_value_list(p)
		expect_token(p, .Paren_Close)
		return call
	}

	return primary
}

parse_term_expr :: proc(p: ^Parser) -> ^Ast_Expr {
	debug(p)
	defer debug(p, end = true)
	pos := p.curr_token.pos
	lhs := parse_factor_expr(p)

	for allow_token(p, .Add) || allow_token(p, .Sub) {
		op := p.prev_token
		rhs := parse_factor_expr(p)

		binary := ast_new(p.ctx.workspace, pos, Ast_Binary_Expr)
		binary.op = op
		binary.lhs = lhs
		binary.rhs = rhs
		lhs = binary
	}

	return lhs
}

parse_factor_expr :: proc(p: ^Parser) -> ^Ast_Expr {
	debug(p)
	defer debug(p, end = true)
	pos := p.curr_token.pos
	lhs := parse_unary_expr(p)

	for allow_token(p, .Mul) || allow_token(p, .Slash_F) {
		op := p.prev_token
		rhs := parse_unary_expr(p)

		binary := ast_new(p.ctx.workspace, pos, Ast_Binary_Expr)
		binary.op = op
		binary.lhs = lhs
		binary.rhs = rhs
		lhs = binary
	}

	return lhs
}

parse_unary_expr :: proc(p: ^Parser) -> ^Ast_Expr {
	debug(p)
	defer debug(p, end = true)
	if allow_token(p, .Sub) {
		pos := p.prev_token.pos
		op := p.prev_token
		unary := ast_new(p.ctx.workspace, pos, Ast_Unary_Expr)
		unary.op = op
		unary.expr = parse_unary_expr(p)
		return unary
	}

	return parse_group_expr(p)
}

parse_group_expr :: proc(p: ^Parser) -> ^Ast_Expr {
	debug(p)
	defer debug(p, end = true)
	if allow_token(p, .Paren_Open) {
		token := p.curr_token
		inner := parse_term_expr(p)
		expect_token(p, .Paren_Close)

		group := ast_new(p.ctx.workspace, token.pos, Ast_Grouping)
		group.expr = inner
		return group
	}

	return parse_css_call(p)
}

parse_css_primary_expr :: proc(p: ^Parser) -> ^Ast_Expr {
	debug(p)
	defer debug(p, end = true)
	token := p.curr_token

	#partial switch token.kind {
	case .String, .True, .False, .Number, .Number_Real, .Size, .Color_Hex, .Ident, .Ident_Dash:
		advance_token(p)
		lit := ast_new(p.ctx.workspace, token.pos, Ast_Literal)
		lit.token = token
		return lit

	case .Calc:
		kw := advance_token(p)
		calc := ast_new(p.ctx.workspace, kw.pos, Ast_Css_Calc)
		expect_token(p, .Paren_Open)
		calc.argument = parse_term_expr(p)
		expect_token(p, .Paren_Close)
		return calc
	}

	error_syntax(p, token.pos, "expected primary expression, got %q", token.text)
	advance_token(p)
	return ast_new(p.ctx.workspace, token.pos, Ast_Literal)
}

is_css_value_start :: proc(kind: Token_Kind) -> bool {
	return(
		kind == .String ||
		kind == .True ||
		kind == .False ||
		kind == .Number ||
		kind == .Number_Real ||
		kind == .Size ||
		kind == .Color_Hex ||
		kind == .Ident ||
		kind == .Ident_Dash ||
		kind == .Current_Color \
	)
}

peek_token :: proc(p: ^Parser, kind: Token_Kind) -> bool {
	return p.curr_token.kind == kind
}

allow_token :: proc(p: ^Parser, kind: Token_Kind) -> bool {
	tok := p.curr_token
	if tok.kind != kind {
		return false
	}
	advance_token(p)
	return true
}

expect_token :: proc(p: ^Parser, kind: Token_Kind, msg := "") -> (Token, bool) #optional_ok {
	token := p.curr_token
	advance_token(p)

	if p.skip_auto_semicolon && is_auto_semicolon(token) {
		token = p.curr_token
		advance_token(p)
	}

	if token.kind == kind {
		return token, true
	}

	if msg != "" {
		error_syntax(p, token.pos, msg)
		return token, false
	}

	expected := token_kind_string[kind]
	got := token_kind_string[token.kind]
	error_syntax(p, token.pos, "expected %s, got %q", expected, got)
	return token, false
}

advance_token :: proc(p: ^Parser) -> Token {
	p.prev_token = p.curr_token
	token := get_token(&p.tokenizer)
	if p.skip_auto_semicolon do if is_auto_semicolon(token) {
		token = get_token(&p.tokenizer)
		// for token.kind != .EOF {
		// 	if token.kind != .Semicolon {
		// 		break
		// 	}
		// 	token = get_token(&p.tokenizer)
		// }
	}
	p.curr_token = token
	return p.prev_token
}

is_auto_semicolon :: proc(token: Token) -> bool {
	return true if token.kind == .Semicolon && token.text == "\n" else false
}

parse_tag :: proc(p: ^Parser) -> ^Ast_Tag {
	assert(p != nil)

	ctx := p.ctx
	assert(ctx != nil)

	work := ctx.workspace
	assert(work != nil)

	debug(p)
	defer debug(p, end = true)

	at := expect_token(p, .Quote)
	open := expect_token(p, .Paren_Open)
	tag := ast_new(work, at.pos, Ast_Tag)

	if !peek_token(p, .Paren_Close) {
		tag.arguments = parse_arg_list(p)
	}

	allow_token(p, .Comma)
	expect_token(p, .Paren_Close)

	return tag
}

parse_stmt :: proc(p: ^Parser, module: ^Module) {
	assert(p != nil)
	assert(p.ctx != nil)

	work := p.ctx.workspace
	assert(work != nil)

	debug(p)
	defer debug(p, end = true)

	peek_next :: proc(p: ^Parser, kind: Token_Kind) -> bool {
		pp := p^
		advance_token(&pp)
		return pp.curr_token.kind == kind
	}

	#partial switch p.curr_token.kind {
	case .Include:
		incl := parse_include(p)
		append(&module.includes, incl)

	case .Require:
		req := parse_require(p)
		append(&module.requires, req)

	case .Ident:
		if peek_next(p, .Colon) {
			parse_decl(p, module)
			break
		}
		fallthrough

	case:
		expr := parse_expr(p)
		stmt := ast_new(work, expr.pos, Ast_Stmt)
		stmt.expr = expr
		append(&module.stmts, stmt)
	}
}

parse_require :: proc(p: ^Parser) -> ^Ast_Require {
	assert(p != nil)
	assert(p.ctx != nil)

	work := p.ctx.workspace
	assert(work != nil)

	debug(p)
	defer debug(p, end = true)

	pos := expect_token(p, .Require).pos
	expect_token(p, .Paren_Open)

	path := expect_token(p, .String)
	expect_token(p, .Paren_Close)

	req := ast_new(work, pos, Ast_Require)
	req.path = path
	return req
}

parse_include :: proc(p: ^Parser) -> ^Ast_Include {
	assert(p != nil)
	assert(p.ctx != nil)

	work := p.ctx.workspace
	assert(work != nil)

	debug(p)
	defer debug(p, end = true)

	pos := expect_token(p, .Include).pos
	expect_token(p, .Paren_Open)
	path := expect_token(p, .String)
	expect_token(p, .Paren_Close)

	incl := ast_new(work, pos, Ast_Include)
	incl.path = path
	return incl
}

parse_api :: proc(p: ^Parser, ident: Token) -> ^Ast_Api_Decl {
	assert(p != nil)
	assert(p.ctx != nil)

	work := p.ctx.workspace
	assert(work != nil)

	debug(p)
	defer debug(p, end = true)

	api := ast_new(work, ident.pos, Ast_Api_Decl)
	api.ident = ast_new(work, ident.pos, Ast_Ident)
	api.ident.token = ident

	#partial switch p.curr_token.kind {
	case .Public:
		advance_token(p)
		api.visibility = .Public

	case .Private:
		advance_token(p)

		api.visibility = .Package

		if allow_token(p, .Paren_Open) {
			mode := expect_token(p, .String)

					// odinfmt: disable
			switch mode.text {
			case `"file"`:   api.visibility = .File
			case `"package"`: api.visibility = .Package
			case:
				error_syntax(p, mode.pos, `expected "file" or "package" got %s`, mode.text)
				api.visibility = .File
			}
			// odinfmt: enable

			expect_token(p, .Paren_Close)
		}

	case:
		token := advance_token(p)
		error_syntax(p, token.pos, "expected 'public' or 'private' got %s", token.text)
	}
	return api
}


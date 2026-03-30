package bet

Parser :: struct {
	tokenizer:  Tokenizer,
	prev_token: Token,
	curr_token: Token,
	workspace:  ^Workspace,
	module:     ^Module,
}

parse_module :: proc(p: ^Parser, w: ^Workspace, module: ^Module) -> bool {
	assert(p != nil)
	assert(w != nil)
	assert(module != nil)

	p.module = module
	p.workspace = w
	// p.module.decls.allocator = ast_allocator(p.workspace)

	error := false

	for p.curr_token.kind != .EOF {
		decl := parse_decl(p)
		append(&module.decls, decl)
	}
	return error
}

parse_decl :: proc(p: ^Parser) -> ^Ast_Decl {
	decl := parse_var(p)
	expect_token(p, .Semicolon)
	return decl
}

parse_var :: proc(p: ^Parser) -> ^Ast_Var_Decl {
	ident := expect_token(p, .Ident)

	if peek_token(p, .String) || peek_token(p, .String_Line) {
		return parse_var_doc(p, ident)
	}

	var := ast_new(p.workspace, ident.pos, Ast_Var)
	var.ident = ast_new(p.workspace, ident.pos, Ast_Ident)
	var.type = parse_var_type(p)

	#partial switch p.curr_token.kind {
	case .Colon:
		var.is_immutable = true
		var.expr = parse_var_initr(p)
	case .Assign:
		var.expr = parse_var_initr(p)
	}

	return var
}

parse_var_initr :: proc(p: ^Parser) -> ^Ast_Expr {
	#partial switch p.curr_token.kind {
	case .Colon:
		advance_token(p)
		return parse_expr(p)
	case:
		advance_token(p)
		return parse_expr(p)
	}
}

parse_var_doc :: proc(p: ^Parser, ident: Token) -> ^Ast_Doc {
	doc := ast_new(p.workspace, ident.pos, Ast_Doc)
	doc.ident = ast_new(p.workspace, ident.pos, Ast_Ident)
	doc.ident.token = ident
	doc.text.literals.allocator = ast_allocator(p.workspace)

	#partial switch p.curr_token.kind {
	case .String:
		str := advance_token(p)
		text := ast_new(p.workspace, str.pos, Ast_Literal)
		append(&doc.text.literals, text)

	case .String_Line:
		str := advance_token(p)
		text := ast_new(p.workspace, str.pos, Ast_Literal)
		append(&doc.text.literals, text)

		for allow_token(p, .String_Line) {
			str = p.prev_token
			text = ast_new(p.workspace, str.pos, Ast_Literal)
			append(&doc.text.literals, text)
		}
	}

	return doc
}

parse_var_type :: proc(p: ^Parser) -> Ast_Type {
	pos := p.curr_token.pos
	expect_token(p, .Colon)
	if peek_token(p, .Assign) || peek_token(p, .Colon) {
		return &infer_type
	}
	return parse_type(p)
}

parse_type :: proc(p: ^Parser) -> Ast_Type {
	// odinfmt: disable
	#partial switch p.curr_token.kind {
	case .Bracket_Open: return parse_type_slice(p)
	case .Map:          return parse_type_map(p)
	}
	// odinfmt: enable

	ident := expect_token(p, .Ident)
	if peek_token(p, .Dot) {
		return parse_qual_ident(p, ident)
	}

	type := ast_new(p.workspace, ident.pos, Ast_Ident)
	type.token = ident
	return type
}

parse_qual_ident :: proc(p: ^Parser, qualifier: Token) -> ^Ast_Qualified_Ident {
	qual_ident := ast_new(p.workspace, qualifier.pos, Ast_Qualified_Ident)
	qual_ident.qualifiers.allocator = ast_allocator(p.workspace)

	q := ast_new(p.workspace, qualifier.pos, Ast_Ident)
	append(&qual_ident.qualifiers, q)

	expect_token(p, .Dot)
	token := expect_token(p, .Ident)

	for allow_token(p, .Dot) {
		ident := ast_new(p.workspace, token.pos, Ast_Ident)
		ident.token = token
		token = expect_token(p, .Ident)
		append(&qual_ident.qualifiers, ident)
	}

	qual_ident.rhs = ast_new(p.workspace, token.pos, Ast_Ident)
	qual_ident.rhs.token = token
	return qual_ident
}

parse_type_slice :: proc(p: ^Parser) -> ^Ast_Type_Slice {
	pos := p.curr_token.pos
	type := ast_new(p.workspace, pos, Ast_Type_Slice)
	expect_token(p, .Bracket_Open)
	expect_token(p, .Bracket_Close)
	type.item_type = parse_var_type(p)
	return type
}

parse_type_map :: proc(p: ^Parser) -> ^Ast_Type_Map {
	kw := expect_token(p, .Map)
	type := ast_new(p.workspace, kw.pos, Ast_Type_Map)

	expect_token(p, .Bracket_Open)
	type.key_type = parse_var_type(p)

	expect_token(p, .Bracket_Close)
	type.value_type = parse_var_type(p)
	return type
}

parse_expr :: proc(p: ^Parser, allow_component := false) -> ^Ast_Expr {
	#partial switch p.curr_token.kind {
	case .Enum:
		return parse_enum_expr(p)
	case .At:
		callee := parse_primary_expr(p)
		return parse_call(p, callee)

	case .Paren_Open:
		if peek_token(p, .If) {
			return parse_if_expr(p)
		}
		if peek_token(p, .Cond) {
			return parse_cond_expr(p)
		}
		return parse_primary_expr(p)
	case:
		if allow_component {
			#partial switch p.curr_token.kind {
			case .Component:
				return parse_component(p)
			case .Css:
				return parse_css(p)
			}
		}

		primary := parse_primary_expr(p)

		#partial switch p.curr_token.kind {
		case .Paren_Open:
			return parse_call(p, primary)
		case .Dot:
			return parse_member_access(p, primary)
		}

		return primary
	}
}

parse_primary_expr :: proc(p: ^Parser) -> ^Ast_Expr {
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
	     .Current_Color:
		advance_token(p)

	case .String_Line, .String_Line_Template:
		lines: [dynamic]^Ast_Literal
		lines.allocator = ast_allocator(p.workspace)
		line := ast_new(p.workspace, pos, Ast_Literal)
		line.token = token
		append(&lines, line)

		for allow_token(p, .String_Line) || allow_token(p, .String_Line_Template) {
			line = ast_new(p.workspace, pos, Ast_Literal)
			line.token = p.prev_token
			append(&lines, line)
		}

	case .Dot:
		ok: bool

		advance_token(p)
		if token, ok = expect_token(p, .Ident); !ok {
			return nil
		}

	case .Ident, .Ident_Dash:
		return parse_ident(p)

	case .Bracket_Open:
		return parse_slice_literal(p)

	case .Map:
		return parse_map_literal(p)

	case .Paren_Open:
		advance_token(p)
		expr := parse_expr(p)
		if expr == nil {
			return nil
		}

		if _, ok := expect_token(p, .Paren_Close); !ok {
			return nil
		}
		group := ast_new(p.workspace, pos, Ast_Grouping)
		group.expr = expr
		return group

	case:
		error_syntax(&p.tokenizer, pos, "invalid expression: %v", p.curr_token)
		return nil
	}

	lit := ast_new(p.workspace, pos, Ast_Literal)
	lit.token = token
	return lit
}

parse_ident :: proc(p: ^Parser) -> ^Ast_Ident {
	token := expect_token(p, .Ident)
	ident := ast_new(p.workspace, token.pos, Ast_Ident)
	ident.token = token
	return ident
}

parse_member_access :: proc(p: ^Parser, object: ^Ast_Expr) -> ^Ast_Member_Access {
	access := ast_new(p.workspace, object.pos, Ast_Member_Access)
	access.objects.allocator = ast_allocator(p.workspace)
	append(&access.objects, object)

	member := parse_member(p)

	for peek_token(p, .Dot) {
		append(&access.objects, member)
		member = parse_member(p)
	}

	access.member = member
	return access
}

parse_member :: proc(p: ^Parser) -> ^Ast_Expr {
	pos := p.curr_token.pos
	expect_token(p, .Dot)

	ident := parse_ident(p)
	if p.curr_token.kind == .Paren_Open {
		return parse_call(p, ident)
	}
	return ident
}

parse_if_expr :: proc(p: ^Parser) -> ^Ast_If_Expr {
	par := expect_token(p, .Paren_Open)
	expr := ast_new(p.workspace, par.pos, Ast_If_Expr)

	expect_token(p, .If)
	expr.cond_expr = parse_expr(p)
	expr.then_expr = parse_expr(p)

	if !peek_token(p, .Paren_Close) {
		expr.else_expr = parse_expr(p)
	}
	expect_token(p, .Paren_Close)

	return expr
}

parse_cond_expr :: proc(p: ^Parser) -> ^Ast_Cond_Expr {
	par := expect_token(p, .Paren_Open)
	expr := ast_new(p.workspace, par.pos, Ast_Cond_Expr)

	expr.branches.allocator = ast_allocator(p.workspace)
	expr.selector = parse_expr(p)

	branch := parse_cond_expr_case(p)
	append(&expr.branches, branch)

	for !peek_token(p, .Paren_Close) {
		branch = parse_cond_expr_case(p)
		append(&expr.branches, branch)
	}
	expect_token(p, .Paren_Close)

	return expr
}

parse_cond_expr_case :: proc(p: ^Parser) -> ^Ast_Cond_Expr_Branch {
	selector := parse_primary_expr(p)
	branch := ast_new(p.workspace, selector.pos, Ast_Cond_Expr_Branch)
	branch.expr = parse_expr(p)
	return branch
}

parse_enum_expr :: proc(p: ^Parser) -> ^Ast_Enum_Literal {
	kw := expect_token(p, .Enum)
	lit := ast_new(p.workspace, kw.pos, Ast_Enum_Literal)

	expect_token(p, .Brace_Open)
	if !peek_token(p, .Brace_Close) {
		lit.members = parse_enum_members(p)
	}

	expect_token(p, .Brace_Close)
	return lit
}

parse_enum_members :: proc(p: ^Parser) -> [dynamic]^Ast_Expr {
	members: [dynamic]^Ast_Expr
	members.allocator = ast_allocator(p.workspace)

	member := parse_primary_expr(p)
	append(&members, member)

	if allow_token(p, .Semicolon) {
		member := parse_primary_expr(p)
		append(&members, member)
	}
	return members
}

parse_call :: proc(p: ^Parser, callee: ^Ast_Expr, builtin := false) -> ^Ast_Expr {
	pos := p.curr_token.pos
	call := ast_new(p.workspace, pos, Ast_Call)
	call.callee = callee

	expect_token(p, .Paren_Open)
	if !peek_token(p, .Paren_Close) {
		call.arguments = parse_expr_list(p)
	}

	expect_token(p, .Paren_Close)
	return call
}

parse_expr_list :: proc(p: ^Parser) -> [dynamic]^Ast_Expr {
	list: [dynamic]^Ast_Expr
	list.allocator = ast_allocator(p.workspace)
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
	type := parse_type_slice(p)

	lit := ast_new(p.workspace, type.pos, Ast_Literal_Slice)
	lit.type = type

	expect_token(p, .Brace_Open)
	if !peek_token(p, .Brace_Close) {
		lit.values = parse_expr_list(p)
	}

	expect_token(p, .Brace_Close)
	return lit
}

parse_map_literal :: proc(p: ^Parser) -> ^Ast_Literal_Map {
	pos := p.curr_token.pos

	lit := ast_new(p.workspace, pos, Ast_Literal_Map)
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
	keys.allocator = ast_allocator(p.workspace)
	vals.allocator = ast_allocator(p.workspace)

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
	pos := p.curr_token.pos
	lit := ast_new(p.workspace, pos, Ast_Component_Literal)
	lit.fields.allocator = ast_allocator(p.workspace)
	lit.elements.allocator = ast_allocator(p.workspace)

	expect_token(p, .Component)
	expect_token(p, .Brace_Open)

	#partial switch p.curr_token.kind {
	case .Brace_Close:
		break
	case .Paren_Open:
		lit.elements = parse_component_body(p)
	case:
		for peek_token(p, .Ident) {
			field := parse_field(p)
			expect_token(p, .Semicolon)
			append(&lit.fields, field)
		}
	}

	expect_token(p, .Brace_Close)
	return lit
}

parse_component_body :: proc(p: ^Parser) -> [dynamic]^Ast_Element {
	elements: [dynamic]^Ast_Element
	elements.allocator = ast_allocator(p.workspace)

	for p.curr_token.kind != .EOF {
		if p.curr_token.kind == .Brace_Close {
			break
		}
		element := parse_element(p)
		append(&elements, element)
	}

	return elements
}

parse_field :: proc(p: ^Parser) -> ^Ast_Field {
	ident := expect_token(p, .Ident)

	field := ast_new(p.workspace, ident.pos, Ast_Field)
	field.ident = ast_new(p.workspace, ident.pos, Ast_Ident)
	field.type = parse_var_type(p)

	#partial switch p.curr_token.kind {
	case .Colon:
		field.is_immutable = true
		field.default_value = parse_field_initr(p)
	case .Assign:
		field.default_value = parse_field_initr(p)
	}

	if peek_token(p, .At) {
		field.tag = parse_field_tag(p)
	}

	return field
}

parse_field_initr :: proc(p: ^Parser) -> ^Ast_Expr {
	return parse_var_initr(p)
}

parse_field_value :: proc(p: ^Parser) -> ^Ast_Expr {
	return parse_expr(p)
}

parse_field_tag :: proc(p: ^Parser) -> ^Ast_Tag_Expr {
	pos := p.curr_token.pos
	expect_token(p, .At)
	ident := expect_token(p, .Ident)

	tag := ast_new(p.workspace, pos, Ast_Tag_Expr)
	tag.callee = ast_new(p.workspace, ident.pos, Ast_Ident)
	tag.is_directive = true
	expect_token(p, .Paren_Open)

	tag.arguments = parse_expr_list(p)
	expect_token(p, .Paren_Close)

	return tag
}

parse_basic_expr :: proc(p: ^Parser) -> ^Ast_Expr {
	token := p.curr_token

	#partial switch token.kind {
	case .String, .String_Template:
		return parse_primary_expr(p)
	case .Number, .Number_Bin, .Number_Hex, .Number_Oct, .Number_Real:
		return parse_primary_expr(p)
	case .True, .False:
		return parse_primary_expr(p)
	case .Ident:
		ident := parse_ident(p)
		if peek_token(p, .Dot) {
			return parse_member_access(p, ident)
		}
		return ident
	}

	error_syntax(&p.tokenizer, token.pos, "expected basic expression, got %s", token)
	return parse_expr(p)
}

parse_element :: proc(p: ^Parser) -> ^Ast_Element {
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
		case .Ident: return parse_component_element(p, open)
		}
		// odinfmt: enable


	}

	error_syntax(&p.tokenizer, p.curr_token.pos, "expected element, got %s", p.curr_token)
	advance_token(p)
	return nil
}

parse_string_element :: proc(p: ^Parser) -> ^Ast_String_Element {
	str := advance_token(p)
	assert(str.kind == .String || str.kind == .String_Template)

	elem := ast_new(p.workspace, str.pos, Ast_String_Element)
	elem.text.literals.allocator = ast_allocator(p.workspace)

	lit := ast_new(p.workspace, str.pos, Ast_Literal)
	lit.token = str

	append(&elem.text.literals, lit)
	return elem
}

parse_string_line_element :: proc(p: ^Parser) -> ^Ast_String_Element {
	line := advance_token(p)
	assert(line.kind == .String_Line || line.kind == .String_Line_Template)

	elem := ast_new(p.workspace, line.pos, Ast_String_Element)
	elem.text.literals.allocator = ast_allocator(p.workspace)

	lit := ast_new(p.workspace, line.pos, Ast_Literal)
	lit.token = line
	append(&elem.text.literals, lit)

	for allow_token(p, .String_Line) || allow_token(p, .String_Line_Template) {
		line = p.prev_token
		lit = ast_new(p.workspace, line.pos, Ast_Literal)
		lit.token = line
		append(&elem.text.literals, lit)
	}

	return elem
}

parse_cond_element_case :: proc(p: ^Parser) -> ^Ast_Cond_Element_Branch {
	pos := p.curr_token.pos
	branch := ast_new(p.workspace, pos, Ast_Cond_Element_Branch)
	branch.selector = parse_basic_expr(p)
	branch.branch = parse_element(p)
	return branch
}

parse_cond_element :: proc(p: ^Parser, open: Token) -> ^Ast_Cond_Element {
	elem := ast_new(p.workspace, open.pos, Ast_Cond_Element)
	elem.branches.allocator = ast_allocator(p.workspace)

	expect_token(p, .Cond)
	elem.cond_expr = parse_expr(p)

	branch := parse_cond_element_case(p)
	append(&elem.branches, branch)

	for !peek_token(p, .Paren_Close) {
		branch = parse_cond_element_case(p)
		append(&elem.branches, branch)
	}

	expect_token(p, .Paren_Close)
	return elem
}

parse_if_element :: proc(p: ^Parser, open: Token) -> ^Ast_If_Element {
	elem := ast_new(p.workspace, open.pos, Ast_If_Element)

	expect_token(p, .If)
	elem.cond_expr = parse_expr(p)
	elem.then_element = parse_element(p)

	if !peek_token(p, .Paren_Close) {
		elem.else_element = parse_element(p)
	}

	expect_token(p, .Paren_Close)
	return elem
}

parse_component_tag :: proc(p: ^Parser) -> Ast_Ident_Any {
	ident := expect_token(p, .Ident)
	if peek_token(p, .Dot) {
		return parse_qual_ident(p, ident)
	}

	ast_ident := ast_new(p.workspace, ident.pos, Ast_Ident)
	ast_ident.token = ident
	return ast_ident
}

parse_element_model :: proc(p: ^Parser) -> Ast_Ident_Any {
	expect_token(p, .Bracket_Open)
	tag := parse_component_tag(p)
	expect_token(p, .Bracket_Close)
	return tag
}

parse_attribute_key :: proc(p: ^Parser) -> ^Ast_Attribute_Key {
	token := p.curr_token

	#partial switch token.kind {
	case .String:
		str := advance_token(p)
		lit := ast_new(p.workspace, str.pos, Ast_Attribute_Key_String)
		lit.token = str
		return lit

	case .Ident_Dash:
		return parse_attribute_key_ident(p, .Ident_Dash)

	case .Ident:
		ident := parse_attribute_key_ident(p, .Ident)
		if peek_token(p, .Colon) {
			return parse_attribute_key_namespaced(p, ident)
		}
		return ident
	}

	advance_token(p)
	error_syntax(&p.tokenizer, token.pos, "expected attribute key, got %s", token)
	return nil
}

parse_attribute_key_ident :: proc(p: ^Parser, kind: Token_Kind) -> ^Ast_Attribute_Key_Ident {
	assert(kind == .Ident || kind == .Ident_Dash)
	token := expect_token(p, kind)
	ident := ast_new(p.workspace, token.pos, Ast_Attribute_Key_Ident)
	ident.token = token
	return ident
}

parse_attribute_key_namespaced :: proc(
	p: ^Parser,
	lhs: ^Ast_Attribute_Key_Ident,
) -> ^Ast_Attribute_Key_Namespaced {
	expect_token(p, .Colon)
	kind := p.curr_token.kind

	#partial switch kind {
	case .Ident, .Ident_Dash:
		rhs := parse_attribute_key_ident(p, kind)
		key := ast_new(p.workspace, lhs.pos, Ast_Attribute_Key_Namespaced)
		key.lhs = lhs
		key.rhs = rhs
		return key
	}

	error_syntax(&p.tokenizer, p.curr_token.pos, "invalid key in attribute declaration")
	advance_token(p)
	return nil
}

parse_attribute :: proc(p: ^Parser) -> ^Ast_Element_Attribute {
	pos := p.curr_token.pos
	attr := ast_new(p.workspace, pos, Ast_Element_Attribute)
	attr.key = parse_attribute_key(p)

	if allow_token(p, .Assign) {
		attr.value = parse_field_value(p)
	}

	return attr
}

parse_attribute_group :: proc(p: ^Parser) -> [dynamic]^Ast_Element_Attribute {
	attrs: [dynamic]^Ast_Element_Attribute
	attrs.allocator = ast_allocator(p.workspace)

	for p.curr_token.kind != .Brace_Close && p.curr_token.kind != .EOF {
		attr := parse_attribute(p)
		append(&attrs, attr)
		allow_token(p, .Comma)
	}

	return attrs
}

parse_component_element :: proc(p: ^Parser, open: Token) -> ^Ast_Component_Element {
	elem := ast_new(p.workspace, open.pos, Ast_Component_Element)
	elem.attributes.allocator = ast_allocator(p.workspace)

	elem.tag = parse_component_tag(p)

	if allow_token(p, .Bracket_Open) {
		elem.model = parse_expr(p)
		expect_token(p, .Bracket_Close)
	}

	for {
		if p.curr_token.kind == .Paren_Close {
			break
		}
		if p.curr_token.kind == .EOF {
			break
		}

		if p.curr_token.kind == .Brace_Open {
			advance_token(p)
			attr_list := ast_new(p.workspace, p.prev_token.pos, Ast_Element_Attribute_List)
			if !peek_token(p, .Brace_Close) {
				attr_list.attributes = parse_attribute_group(p)
			}
			append(&elem.attributes, attr_list)
			expect_token(p, .Brace_Close)
			continue
		}

		child := parse_element(p)
		append(&elem.children, child)
	}

	expect_token(p, .Paren_Close)
	return elem
}

parse_css :: proc(p: ^Parser) -> ^Ast_Css_Rule {
	kw := expect_token(p, .Css)
	rule := ast_new(p.workspace, kw.pos, Ast_Css_Rule)
	rule.parameters.allocator = ast_allocator(p.workspace)
	rule.properties.allocator = ast_allocator(p.workspace)
	rule.nested_rules.allocator = ast_allocator(p.workspace)

	expect_token(p, .Paren_Open)
	if !peek_token(p, .Paren_Close) {
		param := parse_css_parameter(p)
		append(&rule.parameters, param)
		for allow_token(p, .Comma) {
			param = parse_css_parameter(p)
			append(&rule.parameters, param)
		}
	}

	expect_token(p, .Paren_Close)
	parse_css_block(p, rule)
	return rule
}

parse_css_block :: proc(p: ^Parser, rule: ^Ast_Css_Rule) {
	expect_token(p, .Bracket_Open)

	for p.curr_token.kind != .Brace_Close && p.curr_token.kind != .EOF {
		#partial switch p.curr_token.kind {
		case .Ident_Dash, .Ident:
			parse_css_property(p, rule)
		case:
			error_syntax(&p.tokenizer, p.curr_token.pos, "expected CSS rule, got %s", p.curr_token)
			advance_token(p)
		}
	}

	expect_token(p, .Brace_Close)
}

parse_css_parameter :: proc(p: ^Parser) -> ^Ast_Css_Parameter {
	pos := p.curr_token.pos
	param := ast_new(p.workspace, pos, Ast_Css_Parameter)

	ident := expect_token(p, .Ident)
	param.ident = ast_new(p.workspace, ident.pos, Ast_Ident)
	param.ident.token = ident

	if allow_token(p, .Colon) {
		param.type = parse_type(p)
	}
	if allow_token(p, .Assign) {
		param.default_value = parse_css_value_list(p)
	}

	if peek_token(p, .At) {
		param.tag = parse_css_parameter_tag(p)
	}

	return param
}

parse_css_parameter_tag :: proc(p: ^Parser) -> ^Ast_Css_Parameter_Tag {
	pos := p.curr_token.pos
	tag := ast_new(p.workspace, pos, Ast_Css_Parameter_Tag)
	tag.arguments.allocator = ast_allocator(p.workspace)

	expect_token(p, .At)
	expect_token(p, .Def)
	expect_token(p, .Paren_Open)

	ident := expect_token(p, .Ident)
	arg := ast_new(p.workspace, ident.pos, Ast_Ident)
	arg.token = ident
	append(&tag.arguments, arg)

	for allow_token(p, .Comma) {
		ident = expect_token(p, .Ident)
		arg = ast_new(p.workspace, ident.pos, Ast_Ident)
		arg.token = ident
		append(&tag.arguments, arg)
	}

	expect_token(p, .Paren_Close)
	return tag
}

parse_css_property :: proc(p: ^Parser, rule: ^Ast_Css_Rule) {
	pos := p.curr_token.pos
	prop := ast_new(p.workspace, pos, Ast_Css_Property)

	ident := expect_token(p, .Ident)
	prop.ident = ast_new(p.workspace, ident.pos, Ast_Ident)
	prop.ident.token = ident

	expect_token(p, .Colon)
	prop.value = parse_css_value_list(p)

	if allow_token(p, .Bang) {
		expect_token(p, .Important)
		prop.is_important = true
	}

	append(&rule.properties, prop)
}

parse_css_value_list :: proc(p: ^Parser) -> ^Ast_Expr {
	pos := p.curr_token.pos
	group := ast_new(p.workspace, pos, Ast_Css_Value_Group)
	group.terms.allocator = ast_allocator(p.workspace)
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
	pos := p.curr_token.pos
	group := ast_new(p.workspace, pos, Ast_Css_Value_Group)
	group.terms.allocator = ast_allocator(p.workspace)
	group.separator = .Slash

	item := parse_css_value_comma(p)
	append(&group.terms, item)

	for allow_token(p, .Quo) {
		item = parse_css_value_comma(p)
		append(&group.terms, item)
	}

	if len(group.terms) == 1 {
		return group.terms[0]
	}
	return group
}

parse_css_value_comma :: proc(p: ^Parser) -> ^Ast_Expr {
	pos := p.curr_token.pos
	group := ast_new(p.workspace, pos, Ast_Css_Value_Group)
	group.terms.allocator = ast_allocator(p.workspace)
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
	token := p.curr_token
	primary := parse_css_primary_expr(p)

	if p.curr_token.kind == .Paren_Open {
		pos := token.pos
		call := ast_new(p.workspace, pos, Ast_Css_Call)
		call.callee = primary

		expect_token(p, .Paren_Open)
		call.value = parse_css_value_list(p)
		expect_token(p, .Paren_Close)
		return call
	}

	return primary
}

parse_term_expr :: proc(p: ^Parser) -> ^Ast_Expr {
	pos := p.curr_token.pos
	lhs := parse_factor_expr(p)

	for allow_token(p, .Add) || allow_token(p, .Sub) {
		op := p.prev_token
		rhs := parse_factor_expr(p)

		binary := ast_new(p.workspace, pos, Ast_Binary_Expr)
		binary.op = op
		binary.lhs = lhs
		binary.rhs = rhs
		lhs = binary
	}

	return lhs
}

parse_factor_expr :: proc(p: ^Parser) -> ^Ast_Expr {
	pos := p.curr_token.pos
	lhs := parse_unary_expr(p)

	for allow_token(p, .Mul) || allow_token(p, .Quo) {
		op := p.prev_token
		rhs := parse_unary_expr(p)

		binary := ast_new(p.workspace, pos, Ast_Binary_Expr)
		binary.op = op
		binary.lhs = lhs
		binary.rhs = rhs
		lhs = binary
	}

	return lhs
}

parse_unary_expr :: proc(p: ^Parser) -> ^Ast_Expr {
	if allow_token(p, .Sub) {
		pos := p.prev_token.pos
		op := p.prev_token
		unary := ast_new(p.workspace, pos, Ast_Unary_Expr)
		unary.op = op
		unary.expr = parse_unary_expr(p)
		return unary
	}

	return parse_group_expr(p)
}

parse_group_expr :: proc(p: ^Parser) -> ^Ast_Expr {
	if allow_token(p, .Paren_Open) {
		token := p.curr_token
		inner := parse_term_expr(p)
		expect_token(p, .Paren_Close)

		group := ast_new(p.workspace, token.pos, Ast_Grouping)
		group.expr = inner
		return group
	}

	return parse_css_call(p)
}

parse_css_primary_expr :: proc(p: ^Parser) -> ^Ast_Expr {
	token := p.curr_token

	#partial switch token.kind {
	case .String, .True, .False, .Number, .Number_Real, .Size, .Color_Hex, .Ident, .Ident_Dash:
		advance_token(p)
		lit := ast_new(p.workspace, token.pos, Ast_Literal)
		lit.token = token
		return lit

	case .Calc:
		kw := advance_token(p)
		calc := ast_new(p.workspace, kw.pos, Ast_Css_Calc)
		expect_token(p, .Paren_Open)
		calc.argument = parse_term_expr(p)
		expect_token(p, .Paren_Close)
		return calc
	}

	error_syntax(&p.tokenizer, token.pos, "expected primary expression, got %v", token)
	advance_token(p)
	return nil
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
	tok := p.curr_token
	advance_token(p)
	if tok.kind == kind {
		return tok, true
	}

	if msg != "" {
		error_syntax(&p.tokenizer, tok.pos, msg)
		return tok, false
	}

	error_syntax(
		&p.tokenizer,
		tok.pos,
		"expected %s, got %s",
		token_kind_string[tok.kind],
		token_kind_string[kind],
	)
	return tok, false
}

advance_token :: proc(p: ^Parser) -> Token {
	p.prev_token = p.curr_token
	p.curr_token = get_token(&p.tokenizer)
	return p.prev_token
}


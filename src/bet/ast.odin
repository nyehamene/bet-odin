package bet

import "base:intrinsics"
import "core:mem/virtual"

@(require_results)
ast_new :: proc(m: ^Module, pos: Pos, $T: typeid, loc := #caller_location) -> ^T {
	ptr, err := virtual.new(&m.arena, T, loc)
	assert(err == nil)
	ptr.pos = pos
	when intrinsics.type_has_field(T, "variant") {
		ptr.variant = ptr
	}
	return ptr
}

Ast_Decl :: struct {
	pos:     Pos,
	name:    ^Ast_Ident,
	variant: union #shared_nil {
		^Ast_Const_Decl,
		^Ast_Var_Decl,
		^Ast_Doc_Decl,
	},
}

Ast_Const_Decl :: struct {
	using base: Ast_Decl,
	type:       Ast_Type,
	name:       ^Ast_Ident,
	expr:       ^Ast_Expr,
}

Ast_Var_Decl :: struct {
	using base: Ast_Decl,
	type:       Ast_Type,
	ident:      ^Ast_Ident,
	expr:       ^Ast_Expr,
}

Ast_Doc_Decl :: struct {
	using base: Ast_Decl,
	ident:      ^Ast_Ident,
	text:       ^Ast_Literal,
}

Ast_Stmt :: struct {
	pos:     Pos,
	variant: union #shared_nil {
		^Ast_Expr_Stmt,
	},
}

Ast_Stmt_Sequence :: struct {
	pos:   Pos,
	stmts: [dynamic]^Ast_Stmt,
}

Ast_Expr_Stmt :: struct {
	using base: Ast_Stmt,
	expr:       ^Ast_Expr,
}

Ast_Expr :: struct {
	pos:     Pos,
	variant: union #shared_nil {
		^Ast_Component_Literal,
		^Ast_Style_Literal,
		^Ast_Enum_Literal,
		^Ast_Literal,
		^Ast_Literal_Sequence,
		^Ast_Ident,
		^Ast_Member_Access,
		^Ast_Unary_Expr,
		^Ast_Binary_Expr,
		^Ast_If_Expr,
		^Ast_Cond_Expr,
		^Ast_Call_Expr,
		^Ast_Element_Expr,
	},
}

Ast_Type :: union #shared_nil {
	^Ast_Ident,
	^Ast_Member_Access,
}

Ast_Ident :: struct {
	using base: Ast_Expr,
	token:      Token,
}

Ast_Literal :: struct {
	using base: Ast_Expr,
	token:      Token,
}

Ast_Literal_Sequence :: struct {
	using base: Ast_Expr,
	literals:   [dynamic]^Ast_Literal,
}

Ast_Unary_Expr :: struct {
	using base: Ast_Expr,
	op:         Token,
	expr:       ^Ast_Expr,
}

Ast_Binary_Expr :: struct {
	using base: Ast_Expr,
	op:         Token,
	lhs:        ^Ast_Expr,
	rhs:        ^Ast_Expr,
}

Ast_Member_Access :: struct {
	using base: Ast_Expr,
	lhs:        ^Ast_Expr,
	rhs:        ^Ast_Expr,
}

Ast_If_Expr :: struct {
	using base: Ast_Expr,
	pos:        Pos,
	cond_expr:  ^Ast_Expr,
	then_expr:  ^Ast_Expr,
	else_expr:  Maybe(^Ast_Expr),
}

Ast_Cond_Expr :: struct {
	using base: Ast_Expr,
	cond_expr:  ^Ast_Expr,
	branches:   [dynamic]^Ast_Cond_Expr_Branch,
}

Ast_Cond_Expr_Branch :: struct {
	pos:      Pos,
	selector: ^Ast_Literal,
	branch:   ^Ast_Expr,
}

Ast_Call_Expr :: struct {
	using base: Ast_Expr,
	name:       ^Ast_Ident,
	parameters: [dynamic]^Ast_Expr,
}

Ast_Component_Literal :: struct {
	using base: Ast_Expr,
	fields:     [dynamic]^Ast_Field,
}

Ast_Field :: struct {
	pos:           Pos,
	type:          Ast_Type,
	name:          ^Ast_Ident,
	default_value: ^Ast_Expr,
	tag:           ^Ast_Call_Expr,
}

Ast_Enum_Literal :: struct {
	using base: Ast_Expr,
	members:    [dynamic]^Ast_Ident,
}

Ast_Style_Literal :: struct {
	using base: Ast_Expr,
	parameters: [dynamic]^Ast_Style_Parameter,
	properties: [dynamic]^Ast_Style_Property,
}

Ast_Style_Parameter :: struct {
	pos:           Pos,
	type:          Ast_Type,
	name:          ^Ast_Ident,
	default_value: ^Ast_Expr,
	tag:           ^Ast_Call_Expr,
}

Ast_Style_Property :: struct {
	pos:   Pos,
	name:  ^Ast_Ident,
	value: [dynamic]^Ast_Expr,
}

Ast_Element_Expr :: struct {
	using base: Ast_Expr,
	variant:    union #shared_nil {
		^Ast_String_Element,
		^Ast_If_Element,
		^Ast_Cond_Element,
		^Ast_Component_Element,
	},
}

Ast_String_Element :: struct {
	using base: Ast_Element_Expr,
	text:       ^Ast_Literal,
}

Ast_If_Element :: struct {
	using base:   Ast_Element_Expr,
	cond_expr:    ^Ast_Expr,
	then_element: ^Ast_Element_Expr,
	else_element: Maybe(^Ast_Element_Expr),
}

Ast_Cond_Element :: struct {
	using base: Ast_Element_Expr,
	cond_expr:  ^Ast_Expr,
	branches:   [dynamic]^Ast_Cond_Element_Branch,
}

Ast_Cond_Element_Branch :: struct {
	pos:      Pos,
	selector: ^Ast_Expr,
	branch:   ^Ast_Element_Expr,
}

Ast_Component_Element :: struct {
	using base: Ast_Element_Expr,
	tag:        ^Ast_Expr,
	properties: Maybe(^Ast_Component_Element_Property_List),
	attributes: [dynamic]^Ast_Component_Element_Attribute_List,
}

Ast_Component_Element_Property_List :: struct {
	pos:        Pos,
	element:    ^Ast_Component_Element,
	properties: [dynamic]^Ast_Component_Element_Property,
}

Ast_Component_Element_Property :: struct {
	pos:   Pos,
	name:  ^Ast_Ident,
	value: ^Ast_Expr,
}

Ast_Component_Element_Attribute_List :: struct {
	pos:        Pos,
	element:    ^Ast_Component_Element,
	attributes: [dynamic]^Ast_Component_Element_Attribute,
}

Ast_Component_Element_Attribute :: struct {
	pos:   Pos,
	name:  ^Ast_Expr,
	value: ^Ast_Expr,
}


Ast_Builtin :: union #shared_nil {
	^Ast_Call_Expr,
}


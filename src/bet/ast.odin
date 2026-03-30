package bet

import "base:intrinsics"
import "base:runtime"
import "core:mem/virtual"

@(rodata)
infer_type := Ast_Ident {
	token = Token{text = "<infer_type>"},
}

@(require_results)
ast_allocator :: proc(w: ^Workspace) -> runtime.Allocator {
	return virtual.arena_allocator(&w.arena)
}

@(require_results)
ast_new :: proc(w: ^Workspace, pos: Pos, $T: typeid, loc := #caller_location) -> ^T {
	ptr, err := virtual.new(&w.arena, T, loc)
	assert(err == nil)
	ptr.pos = pos
	when intrinsics.type_has_field(T, "variant") {
		ptr.variant = ptr
	}
	return ptr
}

Ast_Decl :: struct {
	pos:     Pos,
	variant: union #shared_nil {
		^Ast_Var_Decl,
	},
}

Ast_Var_Decl :: struct {
	using _: Ast_Decl,
	variant: union #shared_nil {
		^Ast_Var,
		^Ast_Doc,
	},
}

Ast_Var :: struct {
	using _:      Ast_Var_Decl,
	type:         Ast_Type,
	ident:        ^Ast_Ident,
	expr:         ^Ast_Expr,
	is_immutable: bool,
}

Ast_Doc :: struct {
	using _: Ast_Var_Decl,
	ident:   ^Ast_Ident,
	text:    ^Ast_Literal_Sequence,
}

Ast_Stmt :: struct {
	pos:     Pos,
	variant: union #shared_nil {
		^Ast_Expr_Stmt,
	},
}

Ast_Expr_Stmt :: struct {
	using base: Ast_Stmt,
	expr:       ^Ast_Expr,
}

Ast_Expr :: struct {
	pos:     Pos,
	variant: union #shared_nil {
		^Ast_Component_Literal,
		^Ast_Css_Rule,
		^Ast_Css_Value_Group,
		^Ast_Css_Call,
		^Ast_Css_Calc,
		^Ast_Enum_Literal,
		^Ast_Literal,
		^Ast_Literal_Sequence,
		^Ast_Literal_Slice,
		^Ast_Literal_Map,
		^Ast_Ident,
		^Ast_Member_Access,
		^Ast_Unary_Expr,
		^Ast_Binary_Expr,
		^Ast_If_Expr,
		^Ast_Cond_Expr,
		^Ast_Call,
		^Ast_Tag_Expr,
		^Ast_Element,
		^Ast_Grouping,
	},
}

Ast_Type :: union #shared_nil {
	^Ast_Ident,
	^Ast_Qualified_Ident,
	^Ast_Type_Slice,
	^Ast_Type_Map,
}

Ast_Qualified_Ident :: struct {
	pos:        Pos,
	qualifiers: [dynamic]^Ast_Ident,
	rhs:        ^Ast_Ident,
}

Ast_Type_Slice :: struct {
	pos:       Pos,
	item_type: Ast_Type,
}

Ast_Type_Map :: struct {
	pos:        Pos,
	key_type:   Ast_Type,
	value_type: Ast_Type,
}

Ast_Ident :: struct {
	using base: Ast_Expr,
	token:      Token,
}

Ast_Literal :: struct {
	using base: Ast_Expr,
	token:      Token,
}

// string lines
Ast_Literal_Sequence :: struct {
	using base: Ast_Expr,
	literals:   [dynamic]^Ast_Literal,
}

Ast_Literal_Slice :: struct {
	using _: Ast_Expr,
	type:    ^Ast_Type_Slice,
	values:  [dynamic]^Ast_Expr,
}

Ast_Literal_Map :: struct {
	using _: Ast_Expr,
	type:    ^Ast_Type_Map,
	keys:    [dynamic]^Ast_Expr,
	values:  [dynamic]^Ast_Expr,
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
	objects:    [dynamic]^Ast_Expr,
	member:     ^Ast_Expr,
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
	selector:   ^Ast_Expr,
	branches:   [dynamic]^Ast_Cond_Expr_Branch,
}

Ast_Cond_Expr_Branch :: struct {
	pos:      Pos,
	selector: ^Ast_Expr,
	expr:     ^Ast_Expr,
}

Ast_Call :: struct {
	using base:   Ast_Expr,
	callee:       ^Ast_Expr,
	arguments:    [dynamic]^Ast_Expr,
	is_directive: bool,
}

Ast_Component_Literal :: struct {
	using base: Ast_Expr,
	fields:     [dynamic]^Ast_Field,
	elements:   [dynamic]^Ast_Element,
}

Ast_Field :: struct {
	pos:           Pos,
	type:          Ast_Type,
	ident:         ^Ast_Ident,
	default_value: ^Ast_Expr,
	tag:           ^Ast_Tag_Expr,
	is_immutable:  bool,
}

Ast_Tag_Expr :: distinct Ast_Call

Ast_Enum_Literal :: struct {
	using base: Ast_Expr,
	members:    [dynamic]^Ast_Expr,
}

Ast_Ident_Any :: union #shared_nil {
	^Ast_Ident,
	^Ast_Qualified_Ident,
}


Ast_Element :: struct {
	pos:     Pos,
	variant: union #shared_nil {
		^Ast_String_Element,
		^Ast_If_Element,
		^Ast_Cond_Element,
		^Ast_Component_Element,
	},
}

Ast_String_Element :: struct {
	using base: Ast_Element,
	text:       ^Ast_Literal_Sequence,
}

Ast_If_Element :: struct {
	using base:   Ast_Element,
	cond_expr:    ^Ast_Expr,
	then_element: ^Ast_Element,
	else_element: Maybe(^Ast_Element),
}

Ast_Cond_Element :: struct {
	using base: Ast_Element,
	cond_expr:  ^Ast_Expr,
	branches:   [dynamic]^Ast_Cond_Element_Branch,
}

Ast_Cond_Element_Branch :: struct {
	pos:      Pos,
	selector: ^Ast_Expr,
	branch:   ^Ast_Element,
}

Ast_Component_Element :: struct {
	using base: Ast_Element,
	tag:        Ast_Ident_Any,
	model:      Maybe(^Ast_Expr),
	attributes: [dynamic]^Ast_Element_Attribute_List,
	children:   [dynamic]^Ast_Element,
}


Ast_Element_Property_List :: struct {
	pos:        Pos,
	element:    ^Ast_Component_Element,
	properties: [dynamic]^Ast_Element_Property,
}

Ast_Element_Property :: struct {
	pos:   Pos,
	name:  ^Ast_Ident,
	value: ^Ast_Expr,
}

Ast_Element_Attribute_List :: struct {
	pos:        Pos,
	attributes: [dynamic]^Ast_Element_Attribute,
}

Ast_Element_Attribute :: struct {
	pos:   Pos,
	key:   ^Ast_Attribute_Key,
	value: ^Ast_Expr,
}

Ast_Attribute_Key :: struct {
	pos:     Pos,
	variant: union #shared_nil {
		^Ast_Attribute_Key_String,
		^Ast_Attribute_Key_Ident,
		^Ast_Attribute_Key_Namespaced,
	},
}

Ast_Attribute_Key_String :: struct {
	using _: Ast_Attribute_Key,
	token:   Token,
}

Ast_Attribute_Key_Ident :: struct {
	using _: Ast_Attribute_Key,
	token:   Token,
}

Ast_Attribute_Key_Namespaced :: struct {
	using _: Ast_Attribute_Key,
	lhs:     ^Ast_Attribute_Key_Ident,
	rhs:     ^Ast_Attribute_Key_Ident,
}

Ast_Css_Rule :: struct {
	using base:   Ast_Expr,
	parameters:   [dynamic]^Ast_Css_Parameter,
	properties:   [dynamic]^Ast_Css_Property,
	nested_rules: [dynamic]^Ast_Css_Rule_Nested,
}

Ast_Css_Rule_Nested :: struct {
	using base:   Ast_Expr,
	selector:     ^Ast_Ident,
	properties:   [dynamic]^Ast_Css_Property,
	nested_rules: [dynamic]^Ast_Css_Rule_Nested,
}

Ast_Css_Parameter :: struct {
	pos:           Pos,
	type:          Ast_Type,
	ident:         ^Ast_Ident,
	default_value: ^Ast_Expr,
	tag:           ^Ast_Css_Parameter_Tag,
}

Ast_Css_Parameter_Tag :: struct {
	pos:       Pos,
	arguments: [dynamic]^Ast_Expr,
}

Ast_Css_Property :: struct {
	pos:          Pos,
	ident:        ^Ast_Ident,
	value:        ^Ast_Expr,
	is_important: bool,
}

Ast_Css_Value_Group :: struct {
	using _:   Ast_Expr,
	terms:     [dynamic]^Ast_Expr,
	separator: Css_Value_Separator,
}

Ast_Css_Calc :: struct {
	using _:  Ast_Expr,
	argument: ^Ast_Expr,
}

Ast_Grouping :: struct {
	using _: Ast_Expr,
	expr:    ^Ast_Expr,
}

Ast_Css_Call :: struct {
	using _: Ast_Expr,
	callee:  ^Ast_Expr, // Ident
	value:   ^Ast_Expr,
}

Css_Value_Separator :: enum {
	Space,
	Slash,
	Comma,
}


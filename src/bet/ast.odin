package bet

import "base:intrinsics"
import "base:runtime"
import "core:mem/virtual"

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

Ast_Var_Mut :: struct {
	using _: Ast_Var,
	ident:   ^Ast_Ident,
	expr:    Maybe(^Ast_Expr),
}

Ast_Var_Immut :: struct {
	using _: Ast_Var,
	ident:   ^Ast_Ident,
	expr:    ^Ast_Expr,
}

Ast_Var :: struct {
	pos:     Pos,
	type:    Maybe(Ast_Type),
	variant: union #shared_nil {
		^Ast_Var_Mut,
		^Ast_Var_Immut,
	},
}

Ast_Doc :: struct {
	pos:   Pos,
	ident: ^Ast_Ident,
	text:  ^Ast_Literal_Sequence,
}

Ast_Import :: struct {
	pos:   Pos,
	type:  Maybe(Ast_Type), // needed by the formatter
	ident: ^Ast_Ident,
	path:  Token,
}

Ast_Include :: struct {
	pos:  Pos,
	path: Token,
}

Ast_Require :: struct {
	pos:  Pos,
	path: Token,
}

Ast_Stmt :: struct {
	pos:  Pos,
	expr: ^Ast_Expr,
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
		^Ast_Element,
		^Ast_Grouping,
	},
}

Ast_Type_Builtin :: enum {
	None,
	Import,
	// Require,
	// Include,
	// Package,
}

Ast_Type :: union #shared_nil {
	^Ast_Ident,
	^Ast_Type_Slice,
	^Ast_Type_Map,
	Ast_Type_Builtin,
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
	qualifiers: Maybe([dynamic]^Token),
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
	using base: Ast_Expr,
	callee:     ^Ast_Expr,
	arguments:  [dynamic]^Ast_Call_Arg,
}

Ast_Call_Arg :: struct {
	pos:   Pos,
	ident: Maybe(Token),
	value: ^Ast_Expr,
}

Ast_Component_Literal :: struct {
	using base: Ast_Expr,
	fields:     [dynamic]^Ast_Field,
	elements:   [dynamic]^Ast_Element,
}

Ast_Field_Mut :: struct {
	using _: Ast_Field,
	ident:   ^Ast_Ident,
}

Ast_Field_Immut :: struct {
	using _: Ast_Field,
	ident:   ^Ast_Ident,
}

Ast_Field :: struct {
	pos:           Pos,
	type:          Maybe(Ast_Type),
	tag:           Maybe(^Ast_Tag),
	default_value: Maybe(^Ast_Expr),
	variant:       union #shared_nil {
		^Ast_Field_Mut,
		^Ast_Field_Immut,
	},
}

Ast_Tag :: struct {
	pos:       Pos,
	arguments: [dynamic]^Ast_Call_Arg,
}

Ast_Enum_Literal :: struct {
	using base: Ast_Expr,
	members:    [dynamic]^Ast_Expr,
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
	using base:    Ast_Element,
	model:         Maybe(^Ast_Expr),
	tag:           ^Ast_Ident,
	attributes:    [dynamic]^Ast_Element_Attribute_List,
	children:      [dynamic]^Ast_Element,
	inline_styles: [dynamic]^Ast_Css_Rule,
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
	pos:           Pos,
	elem_selector: Maybe(^Ast_Ident),
	attributes:    [dynamic]^Ast_Element_Attribute,
}

Ast_Element_Attribute :: struct {
	pos:       Pos,
	namespace: Maybe(^Ast_Attribute_Namespace),
	key:       ^Ast_Attribute_Key,
	value:     ^Ast_Expr,
}

Ast_Attribute_Namespace :: struct {
	ident:    ^Ast_Ident,
	selector: Maybe(^Ast_Literal_Sequence),
}

Ast_Attribute_Key :: struct {
	pos:     Pos,
	variant: union #shared_nil {
		^Ast_Attribute_Key_String,
		^Ast_Attribute_Key_Ident,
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

Ast_Pseudo_Selector :: struct {
	pos:             Pos,
	is_double_colon: bool,
	expr:            ^Ast_Expr,
}

Ast_Pseudo_Selector_Group :: struct {
	pos:       Pos,
	selectors: [dynamic]^Ast_Pseudo_Selector,
}

Ast_Css_Rule :: struct {
	using base:            Ast_Expr,
	elem_selector:         Maybe(^Ast_Ident),
	parameters:            [dynamic]^Ast_Css_Parameter,
	properties:            [dynamic]^Ast_Css_Property,
	nested_rules:          [dynamic]^Ast_Css_Rule_Nested,
	pseudo_selector_group: Maybe(^Ast_Pseudo_Selector_Group),
}

Ast_Css_Rule_Nested :: struct {
	using base:   Ast_Expr,
	selector:     ^Ast_Ident,
	properties:   [dynamic]^Ast_Css_Property,
	nested_rules: [dynamic]^Ast_Css_Rule_Nested,
}

Ast_Css_Parameter :: struct {
	pos:           Pos,
	type:          Maybe(Ast_Type),
	ident:         ^Ast_Ident,
	default_value: ^Ast_Expr,
	tag:           ^Ast_Css_Parameter_Tag,
}

Ast_Css_Parameter_Tag :: distinct Ast_Tag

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

Api_Visibility :: enum {
	Public,
	File,
	Package,
}

Ast_Api_Decl :: struct {
	pos:        Pos,
	ident:      ^Ast_Ident,
	visibility: Api_Visibility,
}


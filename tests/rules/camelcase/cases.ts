import default_import, { named_import, other_name as local_name, 'string_name' as string_name, fine } from 'some_module';
import * as name_space from 'other_module';
import type { type_import } from 'types_module';
import { type inline_type } from 'types_module';
import required_import = require('required_module');
import alias_import = name_space.inner_name;
import data_json from './data.json' with { type: 'json', some_attribute: 'x' };

export { named_import, local_name as exported_name, local_name as 'string_export' } from './again';
export * as all_exported from './all';
export { default_import, name_space as renamed_space };
export type { type_import };

// Declarations and references.
const one_two = 1, CONST_NAME = 2, _leading = 3, trailing_ = 4, __both_sides__ = 5, snake_Case = 6;
let not_initialized: number;
var old_variable = one_two + CONST_NAME;
not_initialized = old_variable;
old_variable++;
console.log(one_two, _leading, trailing_, __both_sides__, snake_Case);
const use_default = (parameter_one: number, { destructured_one, key: value_name, with_default = 1 }: any, [array_item]: any[], ...rest_items: any[]) => parameter_one + destructured_one + value_name + with_default + array_item + rest_items.length;
function function_name(this: Window, first_param = one_two, second_param?: string): asserts second_param is string { first_param; }
function overloaded_function(a_b: string): void;
function overloaded_function(a_b: number): void;
function overloaded_function(c_d: any) { return c_d; }
declare function declared_function(some_param: number): void;
declare const declared_const: number, declared_other: string;
const expression_name = function inner_name(inner_param: number) { return inner_name(inner_param); };
try { one_two; } catch (caught_error) { console.log(caught_error); }
try { one_two; } catch ({ error_message }) { console.log(error_message); }
for (const loop_item of [1]) loop_item;
for (let loop_key in {}) loop_key;
for (var loop_index = 0; loop_index < 1; loop_index++);
label_name: for (;;) { if (one_two) break label_name; continue label_name; }

// Global variables, and names without a declaration.
undeclared_name = 1;
undeclared_name.property_name;
undeclared_call(1);
new undeclared_constructor();
undeclared_name.property_name = 2;
undeclared_name.first_level.second_level = 3;
undeclared_name.property_name += 1;
undeclared_name.property_name++;
delete undeclared_name.property_name;
undeclared_name[computed_name] = 1;
undeclared_name['string_key'] = 1;
[undeclared_name.array_target] = [1];
({ key: undeclared_name.object_target } = {} as any);
({ key: undeclared_name.object_default = 1 } = {} as any);
[...undeclared_name.rest_target] = [];
undeclared_name!.non_null = 1;
(undeclared_name as any).as_any = 1;
undeclared_name.non_null_member! = 1;
(undeclared_name.as_member as any) = 1;
for (undeclared_name.for_target of []);

// Properties.
const object_value = { some_key: 1, one_two, 'string_key': 2, [one_two]: 3, method_name() {}, get getter_name() { return 1; }, set setter_name(new_value) {}, async *generator_name() {}, nested_key: { deep_key: one_two } };
const { some_key, method_name: renamed_method, nested_key: { deep_key = one_two }, ...other_keys } = object_value;
({ some_key: undeclared_name } = object_value);
({ undeclared_name } = object_value as any);
({ undeclared_name = 1 } = object_value as any);
const spread_value = { ...object_value, some_key };
const parameter_default = (a = one_two, b = { inner_key: one_two }) => a;

// Classes.
class class_name extends base_class implements interface_name<type_argument> {
	field_name = 1;
	static static_field: number;
	declare declared_field: string;
	readonly #private_field = 1;
	accessor accessor_field = 1;
	[one_two] = 1;
	'string_field' = 1;
	constructor(private parameter_property: number, public readonly other_property = one_two, plain_param?: string) { super(); this.assigned_field = this.#private_field; this.#private_field; }
	method_one(method_param: number) { return method_param; }
	#private_method() { return this.#private_method(); }
	get getter_one() { return 1; }
	set setter_one(set_value: number) {}
	overloaded_method(overload_param: string): void;
	overloaded_method(overload_param: any) {}
	static { const static_local = 1; static_local; }
}
abstract class AbstractClass {
	abstract abstract_field: number;
	abstract abstract_method(abstract_param: number): void;
	abstract accessor abstract_accessor: number;
}
const class_expression = class named_expression {};
@decorator_name class Decorated { @decorator_name() decorated_field = 1; method(@parameter_decorator decorated_param: number) {} }

// Types.
interface interface_name<type_param> extends base_interface { property_one: type_param; method_signature(signature_param: number): void; (call_param: string): void; new (construct_param: string): void; [index_param: string]: any }
type type_alias<alias_param extends one_constraint = one_default> = alias_param | typeof one_two | name_space.type_member;
type mapped_type = { [mapped_key in keyof interface_name<any>]: mapped_key };
type function_type = (type_parameter: type_alias, ...rest_parameter: any[]) => type_parameter is string;
type conditional_type<t_param> = t_param extends (infer inferred_type)[] ? inferred_type : never;
type tuple_type = [first_label: string, second_label?: number];
type import_type = import('some_module').imported_type;
enum enum_name { member_one, 'member_two', member_three = member_one }
namespace namespace_name { export const namespace_const = 1; export namespace inner_space {} }
declare module 'ambient_module' { const ambient_const: number; }
declare global { var global_variable: number; interface Window { window_property: string } }
const as_value = one_two as unknown as type_alias<string>, satisfied_value = one_two satisfies number, angle_value = <type_alias<string>>one_two;
const typed_call = function_name<type_alias<string>>;
export const exported_const = 1, exported_two = one_two!;
export default function default_function(default_param: number) {}
export = one_two;

// Special nodes.
import.meta.meta_property;
import.meta.assigned_meta = 1;
import('some_module', { with: { some_attribute: 'x', one_two } });
import('some_module', { with: { some_attribute: { nested_attribute: one_two } }, [one_two]: { some_attribute: 1 } });
import('some_module', one_two);
tagged_template`text ${one_two}`;
`text ${undeclared_name}`;
one_two?.optional_member;
one_two?.optional_member.assigned_member;
typeof undeclared_name;
void undeclared_name, undeclared_name ? undeclared_name : undeclared_name;

// Letters other than ASCII ones, and escapes.
const ñandú_grande = 1, ÑANDÚ_GRANDE = 2, 名前_値 = 3, straße_ß = 4, ŉ_ŉ = 5, escaped\u005fname = 6, \u{61}_b = 7;
ñandú_grande + 名前_値;
/* 𝒳𝒳 */ const after_astral = 1; const 𠮷_𠮷 = 1, 𝒳_x = 2;

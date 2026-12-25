import default_import, { named_import, named_import as renamed_import, plain as plain_import, 'string name' as string_name } from './values';
import * as name_space from './values';
import type { type_import } from './values';
import require_import = require('./values');
declare const other: any;

var var_name = 1, __foo = 2, foo__ = 3, MY_CONST = 4, camelCase = 5, $dollar = 6;
let let_name = var_name;
let_name = other.some_prop;
other.some_prop = 1;
other.some_prop.deep_prop = 1;
other.deep_a.deep_b = other.deep_c.deep_d;
other[var_name] = 1;
other['string_key'] = 1;
other.call_me();
other.call_me().after_call = 1;
new other.new_me();
other?.optional_prop;
undeclared_name = 1;
undeclared_call();
for (const loop_name of [1]) undeclared_call(loop_name);
label_name: for (;;) break label_name;

const object = { key_name: 1, short_hand: var_name, method_name() {}, get getter_name() { return 1; }, 'quoted_name': 1, [other.computed_name]: 1, var_name, ...other.spread_name };
const { key_name, short_hand: renamed_name, method_name: camelName, nested_name: { inner_name, inner_two: inner_renamed }, default_name = 1, other_default: other_renamed = 2, ...rest_name } = other;
const [array_name, [array_inner] = [1], ...array_rest] = other;
({ assign_name: let_name } = other);
({ let_name } = other);
({ let_name = 1 } = other);
[let_name, other.array_prop] = other;

function func_name(param_name: number, { pattern_name, pattern_two: pattern_renamed, pattern_three = 1 }: any, default_param = 1, ...rest_param: any[]) { return param_name; }
const arrow_name = (arrow_param: number) => ({ return_name: arrow_param });
const expression = function expression_name() {};
class class_name extends other.super_name { field_name = 1; #private_name = 2; static static_name = 3; method_name() { return this.#private_name + this.field_name; } get getter_name() { return 1; } set getter_name(value_name) {} constructor(private parameter_name: number) { super(); this.assigned_name = 1; this.#private_name = 2; } static { this.block_name(); } accessor accessor_name = 1; declare declared_name: string; [other.computed_key] = 1; }
abstract class abstract_name { abstract field_name: string; abstract method_name(): void; }
try {} catch (catch_name) {}
interface interface_name { member_name: string; method_name(type_param: number): void; [index_name: string]: any }
type alias_name<generic_name> = generic_name | interface_name | { literal_name: typeof var_name.some_type };
enum enum_name { member_one = 1, 'member_two', member_three = member_one }
namespace module_name { export const inner_const = 1; }
declare module 'ambient_module' { export const ambient_const: string; }
declare function declared_function(declared_param: number): asserts declared_param;
declare global { interface Window { global_name: string } }
function guard_name(value_name: unknown): value_name is string { return true; }
type mapped_name = { [mapped_key in 'a']: mapped_key };
const cast_name = other as alias_name<interface_name>, satisfied = other satisfies class_name, instantiated = func_name<type_arg>;
const meta = import.meta.some_env, dynamic = import('./values').then_name;
const template = `${var_name}` + tagged_name`a`;
const undefined_name = undefined, not_number = NaN, builtin = Array.from_async(Object.some_method, globalThis.global_name);
if (typeof undeclared_type === 'undefined') delete other.deleted_name;
var_name++;
other.prop_name++;
other.prop_name += var_name;
other.a = other.right_name;
other.a = { right_key: other.right_name };

export { var_name, let_name as exported_name, func_name as 'string export' };
export { from_name, from_two as from_renamed } from './values';
export * as all_name from './values';
export default class_name;
export const exported_const = 1;
// eslint-disable-next-line unicorn/id-match
const disabled_name = 1;

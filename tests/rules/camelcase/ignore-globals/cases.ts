/* global some_global */
import default_import, { named_import, other_name as local_name, 'string_name' as string_name, fine as fine_name } from 'some_module';
import * as name_space from 'other_module';
export { again_name } from './again';
export * as all_exported from './all';
const { same_name, key: value_name, other_key: other_key, with_default = 1, renamed: renamed_default = 2, nested: { deep_name }, ...rest_name } = some_global;
const [array_item, second_item = 1] = [same_name, value_name];
const function_name = ({ parameter_name, key: other_parameter }: any, { default_parameter = 1 } = {}) => parameter_name + other_parameter + default_parameter;
({ same_name, assigned: undeclared_name, undeclared_shorthand, undeclared_default = 1 } = some_global);
console.log({ same_name, some_key: same_name, same_name: same_name, [same_name]: 1, method_name() {} });
some_global.written_property = named_import;
some_global.read_property;
undeclared_name = default_import + local_name;
class ClassName { field_name = 1; #private_name = 2; method_name() { this.assigned_name = same_name; } constructor(private parameter_property: number) {} }
label_name: for (const { loop_name } of []) break label_name;
import('module', { with: { attribute_name: '' } });
enum Enum { member_name }
interface Interface { property_name: string }
_private_name_ = CONSTANT_NAME;
matched_123 = other_123;

module tsgo

import json2
import strings

// Requests that run a type walk of a rule in TypeScript's process (tsgo/inproc/api_rules.go):
// methods `veslint/…`, answered only by TypeScript linked into veslint. With `tsc --api` in a
// process of its own the rules walk the types themselves, through the requests of TypeScript's
// API; both give the same answers.

// in_process tells whether TypeScript runs in this process, where the `veslint/…` methods are
// answered, and the rules use them: VESLINT_TSGO_HELPERS=0 makes them walk the types themselves
// there too (both ways give the same answers; tests/run.sh compares them).
pub fn (c &Client) in_process() bool {
	return c.inproc != 0 && !c.no_helpers
}

// linked tells whether TypeScript runs in this process, whatever VESLINT_TSGO_HELPERS says: the
// methods that give what TypeScript's API does not have (modifiers_type_of_mapped_type,
// package_name_of_file, symbol_in_scope and union_type) are answered.
pub fn (c &Client) linked() bool {
	return c.inproc != 0
}

// UnboundMethodStep is a check of unbound-method: the property `name` of the type `typ`, of each
// of its parts (`walk`, checkUnionConstituentsAndReport) or of the type itself.
pub struct UnboundMethodStep {
pub:
	typ  int
	name string
	walk bool
}

// unbound_method_checks runs groups of checks of unbound-method in one request: `groups[i]` steps
// of `steps` after those of the groups before it, stopping at the first that reports. For each
// group: 0 when none reports, else the number of the step that reports (1 for the first) times 4
// plus the message: 1 for `unbound`, 2 for `unboundWithoutThisAnnotation`.
pub fn (mut c Client) unbound_method_checks(snapshot int, project u64, ignore_static bool, groups []int, steps []UnboundMethodStep) ![]int {
	mut b := strings.new_builder(128 + steps.len * 40)
	b.write_string('{"snapshot":')
	b.write_decimal(snapshot)
	b.write_string(',"project":')
	b.write_decimal(i64(project))
	b.write_string(',"ignoreStatic":')
	b.write_string(if ignore_static { 'true' } else { 'false' })
	b.write_string(',"groups":[')
	for i, count in groups {
		if i > 0 {
			b.write_u8(`,`)
		}
		b.write_decimal(count)
	}
	b.write_string('],"types":[')
	for i, step in steps {
		if i > 0 {
			b.write_u8(`,`)
		}
		b.write_decimal(step.typ)
	}
	b.write_string('],"names":[')
	for i, step in steps {
		if i > 0 {
			b.write_u8(`,`)
		}
		b.write_string(json_text(step.name))
	}
	b.write_string('],"walk":[')
	for i, step in steps {
		if i > 0 {
			b.write_u8(`,`)
		}
		b.write_string(if step.walk { 'true' } else { 'false' })
	}
	b.write_string(']}')
	answer := json2.decode[[]int](c.request('veslint/unboundMethodChecks', b.str())!) or {
		return error('invalid response from `veslint/unboundMethodChecks`: ${err.msg()}')
	}
	if answer.len != groups.len {
		return error('invalid response from `veslint/unboundMethodChecks`: ${answer.len} answers for ${groups.len} groups')
	}
	return answer
}

// type_contains tells whether the type contains a type with one of the TypeFlags `flags`
// (typescript-eslint's typeContains, as no-unnecessary-type-assertion walks it).
pub fn (mut c Client) type_contains(snapshot int, project u64, type_id int, flags u32) !bool {
	answer := c.request('veslint/typeContains', '{"snapshot":${snapshot},"project":${project},"type":${type_id},"flags":${flags}}')!
	return match answer {
		'true' { true }
		'false' { false }
		else { error('invalid response from `veslint/typeContains`: ${answer}') }
	}
}

// to_string_like_from_object is isToStringLikeFromObject of no-base-to-string for a type: 0 when
// unknown, 1 when its toString and the others are those of the Object interface, 2 when one is
// user-defined.
pub fn (mut c Client) to_string_like_from_object(snapshot int, project u64, type_id int) !int {
	answer := c.request('veslint/toStringLikeFromObject', '{"snapshot":${snapshot},"project":${project},"type":${type_id}}')!
	return match answer {
		'0' { 0 }
		'1' { 1 }
		'2' { 2 }
		else { error('invalid response from `veslint/toStringLikeFromObject`: ${answer}') }
	}
}

// find_property is the first property of the type, in the order of getPropertiesOfType, whose
// name is `name` (escaped as the API escapes the names of properties); the null symbol when none.
pub fn (mut c Client) find_property(snapshot int, project u64, type_id int, name string) !SymbolResponse {
	return c.symbol_request(snapshot, 'veslint/findProperty', '{"snapshot":${snapshot},"project":${project},"type":${type_id},"name":${json_text(name)}}')!
}

// builtin_symbol_leaf is the step of isBuiltinSymbolLike on a type that is not a union, an
// intersection or a type parameter, and has a symbol (builtinSymbolLeaf in
// tsgo/inproc/api_rules.go): 0 when the symbol does not count, 1 when it is one of `names` declared
// in a default library, 2 with its base types when it is a class or an interface.
pub fn (mut c Client) builtin_symbol_leaf(snapshot int, project u64, type_id int, names []string) !(int, []TypeResponse) {
	answer := c.request('veslint/builtinSymbolLeaf', '{"snapshot":${snapshot},"project":${project},"type":${type_id},"names":[${names.map(json_text(it)).join(',')}]}')!
	match answer {
		'0' {
			return 0, []TypeResponse{}
		}
		'1' {
			return 1, []TypeResponse{}
		}
		else {
			if !answer.starts_with('2') {
				return error('invalid response from `veslint/builtinSymbolLeaf`: ${answer}')
			}
			mut bases := checked_decode[[]TypeResponse]('veslint/builtinSymbolLeaf', answer[1..],
				fast_types)!
			return 2, c.intern_types(snapshot, mut bases)
		}
	}
}

// modifiers_type_of_mapped_type is the modifiersType of a mapped type (the `T` of its `keyof T`,
// the unknown type without one); the null type for another type. Only with TypeScript in this
// process (linked).
pub fn (mut c Client) modifiers_type_of_mapped_type(snapshot int, project u64, type_id int) !TypeResponse {
	return c.type_request(snapshot, 'veslint/modifiersTypeOfMappedType', type_params(snapshot,
		project, type_id))!
}

// symbol_in_scope is `checker.getSymbolsInScope(location, meaning).find(symbol => symbol.name === name)`,
// with the name as the API escapes it; the null symbol when none. Only with TypeScript in this process
// (linked): the API sends the whole list, with every global.
pub fn (mut c Client) symbol_in_scope(snapshot int, project u64, location string, meaning int, name string) !SymbolResponse {
	return c.symbol_request(snapshot, 'veslint/symbolInScope', '{"snapshot":${snapshot},"project":${project},"location":${json_text(request_handle(location))},"meaning":${meaning},"name":${json_text(name)}}')!
}

// union_type is checker.getUnionType(types), which TypeScript's API does not have. Only with
// TypeScript in this process (linked).
pub fn (mut c Client) union_type(snapshot int, project u64, type_ids []int) !TypeResponse {
	return c.type_request(snapshot, 'veslint/unionType', '{"snapshot":${snapshot},"project":${project},"types":[${type_ids.map(it.str()).join(',')}]}')!
}

// package_name_of_file is program.sourceFileToPackageName of TypeScript 6 for a file of the program:
// the name of the package it was resolved in and its path there, '' without one. Only with
// TypeScript in this process (linked).
pub fn (mut c Client) package_name_of_file(snapshot int, project u64, file string) !string {
	answer := c.request('veslint/packageName', json2.encode(SourceFileParams{
		snapshot: snapshot
		project:  project
		file:     file
	}))!
	return json2.decode[string](answer) or {
		return error('invalid response from `veslint/packageName`: ${answer}')
	}
}

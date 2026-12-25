module rules

import estree
import time

// Port of the `unicorn/no-nonstandard-builtin-properties` rule of eslint-plugin-unicorn 81.0.2 (it has
// no options). Its tables (nativeObjects) are below: the latest published edition of ECMAScript,
// proposals of stage 4 and some built-ins of the web.

const unnbp_messages = {
	'no-nonstandard-builtin-properties/nonstandard':      '`{{property}}` is not a standard property of `{{receiver}}`.'
	'no-nonstandard-builtin-properties/noncallable':      '`{{property}}` is not a callable property of `{{receiver}}`.'
	'no-nonstandard-builtin-properties/nonconstructible': '`{{property}}` is not a constructible property of `{{receiver}}`.'
}

// UnnbpInfo is a PropertyInfo of the types `names`, without what they inherit: from Object.prototype,
// or from Function.prototype too.
struct UnnbpInfo {
	names       []string
	is_function bool
	properties  []string
	methods     []string
}

const unnbp_object_properties = ['__proto__', 'constructor']
const unnbp_object_methods = ['__defineGetter__', '__defineSetter__', '__lookupGetter__',
	'__lookupSetter__', 'hasOwnProperty', 'isPrototypeOf', 'propertyIsEnumerable', 'toLocaleString',
	'toString', 'valueOf']
const unnbp_function_properties = ['arguments', 'caller', 'length', 'name']
const unnbp_function_methods = ['apply', 'bind', 'call']

const unnbp_global_objects = ['globalThis', 'global', 'self', 'window']

const unnbp_typed_arrays = ['Uint8Array', 'Int8Array', 'Uint8ClampedArray', 'Int16Array', 'Uint16Array',
	'Int32Array', 'Uint32Array', 'Float16Array', 'Float32Array', 'Float64Array', 'BigInt64Array',
	'BigUint64Array']

// The properties of the constructors and the namespaces.
const unnbp_statics = [
	UnnbpInfo{
		names:       ['AggregateError', 'Error', 'EvalError', 'RangeError', 'ReferenceError',
			'SyntaxError', 'TypeError', 'URIError']
		is_function: true
		properties:  ['prototype']
		methods:     ['isError']
	},
	UnnbpInfo{
		names:   ['Atomics']
		methods: ['add', 'and', 'compareExchange', 'exchange', 'isLockFree', 'load', 'notify',
			'or', 'pause', 'store', 'sub', 'wait', 'waitAsync', 'xor']
	},
	UnnbpInfo{
		names:       ['Array']
		is_function: true
		properties:  ['prototype']
		methods:     ['from', 'fromAsync', 'isArray', 'of']
	},
	UnnbpInfo{
		names:       ['ArrayBuffer']
		is_function: true
		properties:  ['prototype']
		methods:     ['isView']
	},
	UnnbpInfo{
		names:       ['BigInt']
		is_function: true
		properties:  ['prototype']
		methods:     ['asIntN', 'asUintN']
	},
	UnnbpInfo{
		names:       ['Boolean', 'DataView', 'FinalizationRegistry', 'Function', 'Set',
			'SharedArrayBuffer', 'URLSearchParams', 'WeakMap', 'WeakSet', 'WeakRef']
		is_function: true
		properties:  ['prototype']
	},
	UnnbpInfo{
		names:       ['Date']
		is_function: true
		properties:  ['prototype']
		methods:     ['now', 'parse', 'UTC']
	},
	UnnbpInfo{
		names:       ['Map']
		is_function: true
		properties:  ['prototype']
		methods:     ['groupBy']
	},
	UnnbpInfo{
		names:       ['Iterator']
		is_function: true
		properties:  ['prototype']
		methods:     ['concat', 'from', 'zip', 'zipKeyed']
	},
	UnnbpInfo{
		names:       ['Number']
		is_function: true
		properties:  ['prototype', 'EPSILON', 'MAX_SAFE_INTEGER', 'MAX_VALUE', 'MIN_SAFE_INTEGER',
			'MIN_VALUE', 'NaN', 'NEGATIVE_INFINITY', 'POSITIVE_INFINITY']
		methods:     ['isFinite', 'isInteger', 'isNaN', 'isSafeInteger', 'parseFloat', 'parseInt']
	},
	UnnbpInfo{
		names:       ['Object']
		is_function: true
		properties:  ['prototype']
		methods:     ['assign', 'create', 'defineProperties', 'defineProperty', 'entries', 'freeze',
			'fromEntries', 'getOwnPropertyDescriptor', 'getOwnPropertyDescriptors',
			'getOwnPropertyNames', 'getOwnPropertySymbols', 'getPrototypeOf', 'groupBy', 'hasOwn',
			'is', 'isExtensible', 'isFrozen', 'isSealed', 'keys', 'preventExtensions', 'seal',
			'setPrototypeOf', 'values']
	},
	UnnbpInfo{
		names:       ['Promise']
		is_function: true
		properties:  ['prototype']
		methods:     ['all', 'allSettled', 'any', 'race', 'reject', 'resolve', 'try', 'withResolvers']
	},
	UnnbpInfo{
		names:       ['Proxy']
		is_function: true
		methods:     ['revocable']
	},
	UnnbpInfo{
		names:       ['RegExp']
		is_function: true
		properties:  ['prototype']
		methods:     ['escape']
	},
	UnnbpInfo{
		names:       ['String']
		is_function: true
		properties:  ['prototype']
		methods:     ['fromCharCode', 'fromCodePoint', 'raw']
	},
	UnnbpInfo{
		names:       ['Symbol']
		is_function: true
		properties:  ['prototype', 'asyncDispose', 'asyncIterator', 'dispose', 'hasInstance',
			'isConcatSpreadable', 'iterator', 'match', 'matchAll', 'replace', 'search', 'species',
			'split', 'toPrimitive', 'toStringTag', 'unscopables']
		methods:     ['for', 'keyFor']
	},
	UnnbpInfo{
		names:       ['URL']
		is_function: true
		properties:  ['prototype']
		methods:     ['canParse', 'createObjectURL', 'parse', 'revokeObjectURL']
	},
	UnnbpInfo{
		names:       ['Uint8Array']
		is_function: true
		properties:  ['prototype', 'BYTES_PER_ELEMENT']
		methods:     ['from', 'of', 'fromBase64', 'fromHex']
	},
	UnnbpInfo{
		names:   ['JSON']
		methods: ['isRawJSON', 'parse', 'rawJSON', 'stringify']
	},
	UnnbpInfo{
		names:      ['Math']
		properties: ['E', 'LN10', 'LN2', 'LOG10E', 'LOG2E', 'PI', 'SQRT1_2', 'SQRT2']
		methods:    ['abs', 'acos', 'acosh', 'asin', 'asinh', 'atan', 'atan2', 'atanh', 'cbrt',
			'ceil', 'clz32', 'cos', 'cosh', 'exp', 'expm1', 'f16round', 'floor', 'fround', 'hypot',
			'imul', 'log', 'log10', 'log1p', 'log2', 'max', 'min', 'pow', 'random', 'round', 'sign',
			'sin', 'sinh', 'sqrt', 'sumPrecise', 'tan', 'tanh', 'trunc']
	},
	UnnbpInfo{
		names:   ['Reflect']
		methods: ['apply', 'construct', 'defineProperty', 'deleteProperty', 'get',
			'getOwnPropertyDescriptor', 'getPrototypeOf', 'has', 'isExtensible', 'ownKeys',
			'preventExtensions', 'set', 'setPrototypeOf']
	},
	UnnbpInfo{
		names:       ['Int8Array', 'Uint8ClampedArray', 'Int16Array', 'Uint16Array', 'Int32Array',
			'Uint32Array', 'Float16Array', 'Float32Array', 'Float64Array', 'BigInt64Array',
			'BigUint64Array']
		is_function: true
		properties:  ['prototype', 'BYTES_PER_ELEMENT']
		methods:     ['from', 'of']
	},
]

// The properties of the instances.
const unnbp_instances = [
	UnnbpInfo{
		names:      ['Array']
		properties: ['length']
		methods:    ['at', 'concat', 'copyWithin', 'entries', 'every', 'fill', 'filter', 'find',
			'findIndex', 'findLast', 'findLastIndex', 'flat', 'flatMap', 'forEach', 'includes',
			'indexOf', 'join', 'keys', 'lastIndexOf', 'map', 'pop', 'push', 'reduce', 'reduceRight',
			'reverse', 'shift', 'slice', 'some', 'sort', 'splice', 'toReversed', 'toSorted', 'toSpliced',
			'unshift', 'values', 'with']
	},
	UnnbpInfo{
		names:      ['ArrayBuffer']
		properties: ['byteLength', 'detached', 'maxByteLength', 'resizable']
		methods:    ['resize', 'slice', 'transfer', 'transferToFixedLength']
	},
	UnnbpInfo{
		names: ['BigInt', 'Boolean', 'Object']
	},
	UnnbpInfo{
		names:      ['DataView']
		properties: ['buffer', 'byteLength', 'byteOffset']
		methods:    ['getBigInt64', 'getBigUint64', 'getFloat16', 'getFloat32', 'getFloat64', 'getInt16',
			'getInt32', 'getInt8', 'getUint16', 'getUint32', 'getUint8', 'setBigInt64', 'setBigUint64',
			'setFloat16', 'setFloat32', 'setFloat64', 'setInt16', 'setInt32', 'setInt8', 'setUint16',
			'setUint32', 'setUint8']
	},
	UnnbpInfo{
		names:   ['FinalizationRegistry']
		methods: ['register', 'unregister']
	},
	UnnbpInfo{
		names:   ['Date']
		methods: ['getDate', 'getDay', 'getFullYear', 'getHours', 'getMilliseconds', 'getMinutes',
			'getMonth', 'getSeconds', 'getTime', 'getTimezoneOffset', 'getUTCDate', 'getUTCDay',
			'getUTCFullYear', 'getUTCHours', 'getUTCMilliseconds', 'getUTCMinutes', 'getUTCMonth',
			'getUTCSeconds', 'getYear', 'setDate', 'setFullYear', 'setHours', 'setMilliseconds',
			'setMinutes', 'setMonth', 'setSeconds', 'setTime', 'setUTCDate', 'setUTCFullYear',
			'setUTCHours', 'setUTCMilliseconds', 'setUTCMinutes', 'setUTCMonth', 'setUTCSeconds',
			'setYear', 'toDateString', 'toGMTString', 'toISOString', 'toJSON', 'toLocaleDateString',
			'toLocaleTimeString', 'toTemporalInstant', 'toTimeString', 'toUTCString']
	},
	UnnbpInfo{
		names:      ['Map']
		properties: ['size']
		methods:    ['clear', 'delete', 'entries', 'forEach', 'get', 'getOrInsert',
			'getOrInsertComputed', 'has', 'keys', 'set', 'values']
	},
	UnnbpInfo{
		names:   ['Iterator']
		methods: ['drop', 'every', 'filter', 'find', 'flatMap', 'forEach', 'map', 'reduce', 'some',
			'take', 'toArray']
	},
	UnnbpInfo{
		names:   ['Number']
		methods: ['toExponential', 'toFixed', 'toPrecision']
	},
	UnnbpInfo{
		names:   ['Promise']
		methods: ['catch', 'finally', 'then']
	},
	UnnbpInfo{
		names:      ['Set']
		properties: ['size']
		methods:    ['add', 'clear', 'delete', 'difference', 'entries', 'forEach', 'has', 'intersection',
			'isDisjointFrom', 'isSubsetOf', 'isSupersetOf', 'keys', 'symmetricDifference', 'union',
			'values']
	},
	UnnbpInfo{
		names:      ['SharedArrayBuffer']
		properties: ['byteLength', 'growable', 'maxByteLength']
		methods:    ['grow', 'slice']
	},
	UnnbpInfo{
		names:      ['String']
		properties: ['length']
		methods:    ['at', 'anchor', 'big', 'blink', 'bold', 'charAt', 'charCodeAt', 'codePointAt',
			'concat', 'endsWith', 'fixed', 'fontcolor', 'fontsize', 'includes', 'indexOf',
			'isWellFormed', 'italics', 'lastIndexOf', 'link', 'localeCompare', 'match', 'matchAll',
			'normalize', 'padEnd', 'padStart', 'repeat', 'replace', 'replaceAll', 'search', 'slice',
			'small', 'split', 'startsWith', 'strike', 'sub', 'substr', 'substring', 'sup',
			'toLocaleLowerCase', 'toLocaleUpperCase', 'toLowerCase', 'toUpperCase', 'toWellFormed',
			'trim', 'trimEnd', 'trimLeft', 'trimRight', 'trimStart']
	},
	UnnbpInfo{
		names:      ['Symbol']
		properties: ['description']
	},
	UnnbpInfo{
		names:      ['URL']
		properties: ['hash', 'host', 'hostname', 'href', 'origin', 'password', 'pathname', 'port',
			'protocol', 'search', 'searchParams', 'username']
		methods:    ['toJSON']
	},
	UnnbpInfo{
		names:      ['URLSearchParams']
		properties: ['size']
		methods:    ['append', 'delete', 'entries', 'forEach', 'get', 'getAll', 'has', 'keys',
			'set', 'sort', 'values']
	},
	UnnbpInfo{
		names:   ['WeakMap']
		methods: ['delete', 'get', 'getOrInsert', 'getOrInsertComputed', 'has', 'set']
	},
	UnnbpInfo{
		names:   ['WeakSet']
		methods: ['add', 'delete', 'has']
	},
	UnnbpInfo{
		names:   ['WeakRef']
		methods: ['deref']
	},
	UnnbpInfo{
		names:      ['Uint8Array']
		properties: ['BYTES_PER_ELEMENT', 'buffer', 'byteLength', 'byteOffset', 'length']
		methods:    ['at', 'copyWithin', 'entries', 'every', 'fill', 'filter', 'find', 'findIndex',
			'findLast', 'findLastIndex', 'forEach', 'includes', 'indexOf', 'join', 'keys', 'lastIndexOf',
			'map', 'reduce', 'reduceRight', 'reverse', 'set', 'slice', 'some', 'sort', 'subarray',
			'toReversed', 'toSorted', 'values', 'with', 'setFromBase64', 'setFromHex', 'toBase64',
			'toHex']
	},
	UnnbpInfo{
		names:      ['Int8Array', 'Uint8ClampedArray', 'Int16Array', 'Uint16Array', 'Int32Array',
			'Uint32Array', 'Float16Array', 'Float32Array', 'Float64Array', 'BigInt64Array',
			'BigUint64Array']
		properties: ['BYTES_PER_ELEMENT', 'buffer', 'byteLength', 'byteOffset', 'length']
		methods:    ['at', 'copyWithin', 'entries', 'every', 'fill', 'filter', 'find', 'findIndex',
			'findLast', 'findLastIndex', 'forEach', 'includes', 'indexOf', 'join', 'keys', 'lastIndexOf',
			'map', 'reduce', 'reduceRight', 'reverse', 'set', 'slice', 'some', 'sort', 'subarray',
			'toReversed', 'toSorted', 'values', 'with']
	},
	UnnbpInfo{
		names:      ['Error', 'EvalError', 'RangeError', 'ReferenceError', 'SyntaxError', 'TypeError',
			'URIError']
		properties: ['message', 'name', 'stack', 'cause']
	},
	UnnbpInfo{
		names:      ['AggregateError']
		properties: ['message', 'name', 'stack', 'cause', 'errors']
	},
	UnnbpInfo{
		names:       ['Function']
		is_function: true
		properties:  ['prototype']
	},
	UnnbpInfo{
		names:      ['RegExp']
		properties: ['dotAll', 'flags', 'global', 'hasIndices', 'ignoreCase', 'multiline', 'source',
			'sticky', 'unicode', 'unicodeSets', 'lastIndex']
		methods:    ['compile', 'exec', 'test']
	},
]

// The properties of the prototypes that are not those of the instances.
const unnbp_prototypes = [
	UnnbpInfo{
		names:      ['Error', 'EvalError', 'RangeError', 'ReferenceError', 'SyntaxError', 'TypeError',
			'URIError', 'AggregateError']
		properties: ['message', 'name', 'stack']
	},
	UnnbpInfo{
		names:       ['Function']
		is_function: true
	},
	UnnbpInfo{
		names:      ['RegExp']
		properties: ['dotAll', 'flags', 'global', 'hasIndices', 'ignoreCase', 'multiline', 'source',
			'sticky', 'unicode', 'unicodeSets']
		methods:    ['compile', 'exec', 'test']
	},
]

enum UnnbpUsage {
	instance
	prototype
	static_
}

// UnnbpReference is a reference to a native object: one of its type, its prototype or its constructor.
struct UnnbpReference {
	type_name string
	usage     UnnbpUsage
}

fn (mut c Checker) lint_unicorn_no_nonstandard_builtin_properties(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .member_expression {
			continue
		}
		stats.checked++
		reference := c.unnbp_native_reference(root, t, unternary_node(t, node, .object)) or {
			continue
		}
		property := c.unc_static_property_name(t, node) or { continue }
		info := unnbp_info(reference) or { continue }
		if unnbp_is_indexed_access(reference, property) {
			continue
		}
		mut message_id := 'no-nonstandard-builtin-properties/nonstandard'
		is_callable := unnbp_is_callable(info, property)
		if is_callable || unnbp_is_property(info, property) {
			if property == 'constructor' {
				continue
			}
			match unnbp_call_kind(t, node) {
				'construct' {
					message_id = 'no-nonstandard-builtin-properties/nonconstructible'
				}
				'call' {
					if is_callable {
						continue
					}
					message_id = 'no-nonstandard-builtin-properties/noncallable'
				}
				else {
					continue
				}
			}
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: message_id
			data:       {
				'property': property
				'receiver': match reference.usage {
					.static_ { reference.type_name }
					.prototype { '${reference.type_name}.prototype' }
					.instance { '${reference.type_name} instances' }
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unnbp_find is the entry of the type in a table.
fn unnbp_find(table []UnnbpInfo, type_name string) ?UnnbpInfo {
	for info in table {
		if type_name in info.names {
			return info
		}
	}
	return none
}

// unnbp_info is `nativeObjects.get(typeName)?.[usage]`.
fn unnbp_info(reference UnnbpReference) ?UnnbpInfo {
	if reference.usage == .static_ {
		return unnbp_find(unnbp_statics, reference.type_name)
	}
	if reference.usage == .prototype {
		if info := unnbp_find(unnbp_prototypes, reference.type_name) {
			return info
		}
	}
	return unnbp_find(unnbp_instances, reference.type_name)
}

// unnbp_is_callable is `propertyInfo.callable.has(name)`.
fn unnbp_is_callable(info UnnbpInfo, name string) bool {
	return name in info.methods || name in unnbp_object_methods
		|| (info.is_function && name in unnbp_function_methods)
}

// unnbp_is_property: a standard property that is not callable.
fn unnbp_is_property(info UnnbpInfo, name string) bool {
	return name in info.properties || name in unnbp_object_properties
		|| (info.is_function && name in unnbp_function_properties)
}

// unnbp_is_indexed_access ports isIndexedAccess: an element of an array, a string or a typed array.
fn unnbp_is_indexed_access(reference UnnbpReference, property string) bool {
	if reference.usage != .instance {
		return false
	}
	if reference.type_name in ['Array', 'String'] {
		return property != '' && property.bytes().all(it.is_digit())
			&& (property == '0' || property[0] != `0`) && js_string_to_number(property) <= 4294967294
	}
	return reference.type_name in unnbp_typed_arrays
		&& (property == '-0' || js_number_to_string(js_string_to_number(property)) == property)
}

// unnbp_type_name ports getNativeTypeNameFromReference: the global a reference (`Array`,
// `globalThis.Array`) is of, '' for none.
fn (mut c Checker) unnbp_type_name(root C.vt_node, t &estree.EsTree, from int) string {
	node := unb_unwrap_chain_and_ts(t, from)
	if un_is_type(t, node, .identifier) {
		name := unternary_name(t, node)
		return if unnbp_is_native(name) && c.unb_is_global_identifier(root, t, node) {
			name
		} else {
			''
		}
	}
	if !un_is_type(t, node, .member_expression) {
		return ''
	}
	name := c.unc_static_property_name(t, node) or { return '' }
	object := unb_unwrap_chain_and_ts(t, unternary_node(t, node, .object))
	return if unnbp_is_native(name) && unternary_name(t, object) in unnbp_global_objects
		&& c.unb_is_global_identifier(root, t, object) {
		name
	} else {
		''
	}
}

fn unnbp_is_native(name string) bool {
	return unnbp_statics.any(name in it.names)
}

// unnbp_native_reference ports resolveNativeObjectReference.
fn (mut c Checker) unnbp_native_reference(root C.vt_node, t &estree.EsTree, from int) ?UnnbpReference {
	node := unb_unwrap_chain_and_ts(t, from)
	if node < 0 {
		return none
	}
	mut type_name := ''
	mut usage := UnnbpUsage.instance
	match t.typ(node) {
		.member_expression, .identifier {
			usage = .static_
			if t.typ(node) == .member_expression
				&& c.unc_static_property_name(t, node) or { '' } == 'prototype' {
				type_name = c.unnbp_type_name(root, t, unternary_node(t, node, .object))
				if type_name != '' {
					usage = .prototype
				}
			}
			if type_name == '' {
				type_name = c.unnbp_type_name(root, t, node)
			}
		}
		.literal {
			type_name = unnbp_literal_type(t, node)
		}
		.new_expression {
			type_name = c.unnbp_type_name(root, t, unternary_node(t, node, .callee))
		}
		.unary_expression {
			argument := unb_unwrap_chain_and_ts(t, unternary_node(t, node, .argument))
			if unternary_operator(t, node) in ['+', '-'] && un_is_type(t, argument, .literal) {
				type_name = unnbp_literal_type(t, argument)
				if type_name !in ['Number', 'BigInt'] {
					return none
				}
			}
		}
		.array_expression {
			type_name = 'Array'
		}
		.template_literal {
			type_name = 'String'
		}
		else {}
	}
	return if type_name == '' { none } else { UnnbpReference{type_name, usage} }
}

// unnbp_literal_type ports resolveLiteralReference, '' for `null`.
fn unnbp_literal_type(t &estree.EsTree, node int) string {
	if un_is_regex_literal(t, node) {
		return 'RegExp'
	}
	if unb_is_bigint_literal(t, node) {
		return 'BigInt'
	}
	return match t.get(node, .value) {
		bool { 'Boolean' }
		f64 { 'Number' }
		string { 'String' }
		else { '' }
	}
}

// unnbp_call_kind ports getCallKind: 'call', 'construct' or '' for a read.
fn unnbp_call_kind(t &estree.EsTree, from int) string {
	node := unb_outermost_chain_and_ts(t, from)
	parent := t.nodes[node].parent
	if parent < 0 {
		return ''
	}
	return match t.typ(parent) {
		.call_expression {
			if unternary_node(t, parent, .callee) == node { 'call' } else { '' }
		}
		.new_expression {
			if unternary_node(t, parent, .callee) == node { 'construct' } else { '' }
		}
		.class_declaration, .class_expression {
			if unternary_node(t, parent, .super_class) == node { 'construct' } else { '' }
		}
		.tagged_template_expression {
			if unternary_node(t, parent, .tag) == node { 'call' } else { '' }
		}
		else {
			''
		}
	}
}

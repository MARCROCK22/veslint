module react_compiler

// Port of PrintHIR.ts: the text of the IR, byte for byte as the oracle prints it. Nothing in the analysis
// reads it, except print_function_signature-like keys some passes use as names.

// print_function_with_outlined is printFunctionWithOutlined: what is compared after every pass.
pub fn print_function_with_outlined(func &HIRFunction) string {
	mut out := print_function(func)
	for outlined in func.env.outlined_functions {
		out += '\n\nfunction ${outlined.func.id}:\n${print_hir(&outlined.func.body)}'
	}
	return out
}

pub fn print_function(func &HIRFunction) string {
	name := if func.id != '' { func.id } else { '<<anonymous>>' }
	hint := if func.name_hint != '' { ' ' + func.name_hint } else { '' }
	mut lines := ['${name}${hint}(${func.params.map(print_item(it)).join(', ')}): ${print_place(func.returns)}']
	lines << func.directives
	lines << print_hir(&func.body)
	return lines.join('\n')
}

pub fn print_hir(ir &HIR) string {
	mut lines := []string{}
	for id, block in ir.blocks {
		lines << 'bb${id} (${block.kind.text()}):'
		if block.preds.len > 0 {
			lines << '  predecessor blocks: ' + block.preds.map('bb${it}').join(' ')
		}
		for phi in block.phis {
			lines << '  ' + print_phi(phi)
		}
		for instr in block.instructions {
			lines << '  ' + print_instruction(instr)
		}
		for line in print_terminal(block.terminal) {
			lines << '  ' + line
		}
	}
	return lines.join('\n')
}

pub fn print_instruction(instr &Instruction) string {
	mut value := print_instruction_value(instr.value)
	if instr.has_effects {
		value += '\n    ' + instr.effects.map(print_aliasing_effect(it)).join('\n    ')
	}
	if isnil(instr.lvalue) {
		return '[${instr.id}] ${value}'
	}
	return '[${instr.id}] ${print_place(instr.lvalue)} = ${value}'
}

pub fn print_phi(phi &Phi) string {
	mut operands := []string{cap: phi.operands.len}
	for block, place in phi.operands {
		operands << 'bb${block}: ${print_place(place)}'
	}
	identifier := phi.place.identifier
	return '${print_place(phi.place)}${print_mutable_range(identifier)}${print_type(identifier.type_)}: phi(${operands.join(', ')})'
}

// block_or_empty prints a block id, which is falsy upstream when it is 0.
fn block_or_empty(id int) string {
	return if id > 0 { 'bb${id}' } else { '' }
}

// print_terminal gives the lines of a terminal.
pub fn print_terminal(t &Terminal) []string {
	id := '[${t.id}]'
	mut effects := ''
	if t.has_effects {
		effects = '\n    ' + t.effects.map(print_aliasing_effect(it)).join('\n    ')
	}
	if t.kind == .switch_ {
		mut lines := ['${id} Switch (${print_place(t.test)})']
		for case_ in t.cases {
			if isnil(case_.test) {
				lines << '  Default: bb${case_.block}'
			} else {
				lines << '  Case ${print_place(case_.test)}: bb${case_.block}'
			}
		}
		if t.fallthrough > 0 {
			lines << '  Fallthrough: bb${t.fallthrough}'
		}
		return lines
	}
	text := match t.kind {
		.if_ {
			fallthrough := if t.fallthrough > 0 { ' fallthrough=bb${t.fallthrough}' } else { '' }
			'If (${print_place(t.test)}) then:bb${t.consequent} else:bb${t.alternate}${fallthrough}'
		}
		.branch {
			'Branch (${print_place(t.test)}) then:bb${t.consequent} else:bb${t.alternate} fallthrough:bb${t.fallthrough}'
		}
		.logical {
			'Logical ${t.operator} test:bb${t.test_block} fallthrough=bb${t.fallthrough}'
		}
		.ternary {
			'Ternary test:bb${t.test_block} fallthrough=bb${t.fallthrough}'
		}
		.optional {
			'Optional (optional=${t.optional}) test:bb${t.test_block} fallthrough=bb${t.fallthrough}'
		}
		.throw_ {
			'Throw ${print_place(t.value)}'
		}
		.return_ {
			'Return ${t.return_variant.text()} ${print_place(t.value)}${effects}'
		}
		.goto_ {
			'Goto${if t.goto_variant == .continue_ { '(Continue)' } else { '' }} bb${t.block}'
		}
		.do_while {
			'DoWhile loop=bb${t.loop} test=bb${t.test_block} fallthrough=bb${t.fallthrough}'
		}
		.while_ {
			'While test=bb${t.test_block} loop=bb${t.loop} fallthrough=${block_or_empty(t.fallthrough)}'
		}
		.for_ {
			update := if t.update == no_id { 'null' } else { t.update.str() }
			'For init=bb${t.init} test=bb${t.test_block} loop=bb${t.loop} update=bb${update} fallthrough=bb${t.fallthrough}'
		}
		.for_of {
			'ForOf init=bb${t.init} test=bb${t.test_block} loop=bb${t.loop} fallthrough=bb${t.fallthrough}'
		}
		.for_in {
			'ForIn init=bb${t.init} loop=bb${t.loop} fallthrough=bb${t.fallthrough}'
		}
		.label {
			'Label block=bb${t.block} fallthrough=${block_or_empty(t.fallthrough)}'
		}
		.sequence {
			'Sequence block=bb${t.block} fallthrough=bb${t.fallthrough}'
		}
		.unreachable {
			'Unreachable'
		}
		.unsupported {
			'Unsupported'
		}
		.maybe_throw {
			handler := if t.handler == no_id { '(none)' } else { 'bb${t.handler}' }
			'MaybeThrow continuation=bb${t.continuation} handler=${handler}${effects}'
		}
		.scope {
			'Scope ${print_reactive_scope_summary(t.scope)} block=bb${t.block} fallthrough=bb${t.fallthrough}'
		}
		.pruned_scope {
			'<pruned> Scope ${print_reactive_scope_summary(t.scope)} block=bb${t.block} fallthrough=bb${t.fallthrough}'
		}
		.try_ {
			binding := if isnil(t.handler_binding) {
				''
			} else {
				' handlerBinding=(${print_place(t.handler_binding)})'
			}
			'Try block=bb${t.block} handler=bb${t.handler}${binding} fallthrough=bb${t.fallthrough}'
		}
		.switch_ {
			''
		}
	}
	return ['${id} ${text}']
}

fn print_object_property_key(key ObjectPropertyKey) string {
	return match key.kind {
		.identifier { key.name }
		.string_ { '"${key.name}"' }
		.computed { '[${print_place(key.computed)}]' }
		.number { js_number_string(key.number) }
	}
}

fn print_object_property(p ObjectProperty) string {
	if p.is_spread {
		return '...${print_place(p.place)}'
	}
	return '${print_object_property_key(p.key)}: ${print_place(p.place)}'
}

pub fn print_item(item PlaceItem) string {
	return match item.kind {
		.place { print_place(item.place) }
		.spread { '...${print_place(item.place)}' }
		.hole { '<hole>' }
	}
}

pub fn print_pattern(pattern &Pattern) string {
	return match pattern.kind {
		.array { '[ ${pattern.items.map(print_item(it)).join(', ')} ]' }
		.object { '{ ${pattern.properties.map(print_object_property(it)).join(', ')} }' }
	}
}

pub fn print_instruction_value(v &InstructionValue) string {
	return match v.kind {
		.array_expression {
			'Array [${v.elements.map(print_item(it)).join(', ')}]'
		}
		.object_expression {
			'Object { ${v.properties.map(print_object_property(it)).join(', ')} }'
		}
		.unary_expression {
			'Unary ${print_place(v.value)}'
		}
		.binary_expression {
			'Binary ${print_place(v.left)} ${v.operator} ${print_place(v.right)}'
		}
		.new_expression {
			'New ${print_place(v.callee)}(${v.args.map(print_item(it)).join(', ')})'
		}
		.call_expression {
			'Call ${print_place(v.callee)}(${v.args.map(print_item(it)).join(', ')})'
		}
		.method_call {
			'MethodCall ${print_place(v.receiver)}.${print_place(v.property)}(${v.args.map(print_item(it)).join(', ')})'
		}
		.jsx_text {
			'JSXText ${json_string(v.text)}'
		}
		.primitive {
			if v.primitive.kind == .undefined { '<undefined>' } else { json_primitive(v.primitive) }
		}
		.type_cast_expression {
			'TypeCast ${print_place(v.value)}: ${print_type(v.type_)}'
		}
		.jsx_expression {
			print_jsx(v)
		}
		.jsx_fragment {
			'JsxFragment [${v.children.map(print_place(it)).join(', ')}]'
		}
		.unsupported_node {
			'UnsupportedNode ${v.node.typ.name()}'
		}
		.load_local {
			'LoadLocal ${print_place(v.place)}'
		}
		.declare_local {
			'DeclareLocal ${v.lvalue.kind.text()} ${print_place(v.lvalue.place)}'
		}
		.declare_context {
			'DeclareContext ${v.lvalue.kind.text()} ${print_place(v.lvalue.place)}'
		}
		.store_local {
			'StoreLocal ${v.lvalue.kind.text()} ${print_place(v.lvalue.place)} = ${print_place(v.value)}'
		}
		.load_context {
			'LoadContext ${print_place(v.place)}'
		}
		.store_context {
			'StoreContext ${v.lvalue.kind.text()} ${print_place(v.lvalue.place)} = ${print_place(v.value)}'
		}
		.destructure {
			'Destructure ${v.lvalue.kind.text()} ${print_pattern(v.lvalue.pattern)} = ${print_place(v.value)}'
		}
		.property_load {
			'PropertyLoad ${print_place(v.object)}.${v.property_name.text()}'
		}
		.property_store {
			'PropertyStore ${print_place(v.object)}.${v.property_name.text()} = ${print_place(v.value)}'
		}
		.property_delete {
			'PropertyDelete ${print_place(v.object)}.${v.property_name.text()}'
		}
		.computed_load {
			'ComputedLoad ${print_place(v.object)}[${print_place(v.property)}]'
		}
		.computed_store {
			'ComputedStore ${print_place(v.object)}[${print_place(v.property)}] = ${print_place(v.value)}'
		}
		.computed_delete {
			'ComputedDelete ${print_place(v.object)}[${print_place(v.property)}]'
		}
		.object_method, .function_expression {
			func := v.lowered_func
			kind := if v.kind == .function_expression { 'Function' } else { 'ObjectMethod' }
			name := if v.kind == .function_expression { v.name } else { '' }
			context := func.context.map(print_place(it)).join(',')
			effects := func.aliasing_effects.map(print_aliasing_effect(it)).join(', ')
			'${kind} ${name} @context[${context}] @aliasingEffects=[${effects}]\n      ${print_function(func).replace('\n', '\n      ')}'
		}
		.tagged_template_expression {
			'${print_place(v.tag)}`${v.quasis[0].raw}`'
		}
		.logical_expression {
			'Logical ${print_instruction_value(v.left_value)} ${v.operator} ${print_instruction_value(v.right_value)}'
		}
		.sequence_expression {
			mut lines := ['Sequence']
			for instr in v.instructions {
				lines << '    ${print_instruction(instr)}'
			}
			lines << '    ${print_instruction_value(v.inner_value)}'
			lines.join('\n')
		}
		.conditional_expression {
			'Ternary ${print_instruction_value(v.test_value)} ? ${print_instruction_value(v.consequent_value)} : ${print_instruction_value(v.alternate_value)}'
		}
		.template_literal {
			mut text := '`'
			for i, place in v.subexprs {
				text += v.quasis[i].raw + '\${' + print_place(place) + '}'
			}
			text + v.quasis[v.quasis.len - 1].raw + '`'
		}
		.load_global {
			b := v.binding
			match b.kind {
				.global {
					'LoadGlobal(global) ${b.name}'
				}
				.module_local {
					'LoadGlobal(module) ${b.name}'
				}
				.import_default {
					"LoadGlobal import ${b.name} from '${b.module_}'"
				}
				.import_namespace {
					"LoadGlobal import * as ${b.name} from '${b.module_}'"
				}
				.import_specifier {
					if b.imported != b.name {
						"LoadGlobal import { ${b.imported} as ${b.name} } from '${b.module_}'"
					} else {
						"LoadGlobal import { ${b.name} } from '${b.module_}'"
					}
				}
			}
		}
		.store_global {
			'StoreGlobal ${v.text} = ${print_place(v.value)}'
		}
		.optional_expression {
			'OptionalExpression ${print_instruction_value(v.inner_value)}'
		}
		.reg_exp_literal {
			'RegExp /${v.text}/${v.text2}'
		}
		.meta_property {
			'MetaProperty ${v.text}.${v.text2}'
		}
		.await {
			'Await ${print_place(v.value)}'
		}
		.get_iterator {
			'GetIterator collection=${print_place(v.collection)}'
		}
		.iterator_next {
			'IteratorNext iterator=${print_place(v.iterator)} collection=${print_place(v.collection)}'
		}
		.next_property_of {
			'NextPropertyOf ${print_place(v.value)}'
		}
		.debugger {
			'Debugger'
		}
		.postfix_update {
			'PostfixUpdate ${print_place(v.update_lvalue)} = ${print_place(v.value)} ${v.operator}'
		}
		.prefix_update {
			'PrefixUpdate ${print_place(v.update_lvalue)} = ${v.operator} ${print_place(v.value)}'
		}
		.start_memoize {
			if v.has_deps {
				'StartMemoize deps=${v.deps.map(print_manual_memo_dependency(it, false)).join(',')}'
			} else {
				'StartMemoize deps=(none)'
			}
		}
		.finish_memoize {
			'FinishMemoize decl=${print_place(v.decl)}${if v.pruned { ' pruned' } else { '' }}'
		}
	}
}

fn print_jsx(v &InstructionValue) string {
	mut props := ''
	for attribute in v.props {
		if attribute.is_spread {
			props += ' ...${print_place(attribute.place)}'
		} else {
			props += ' ${attribute.name}={${print_place(attribute.place)}}'
		}
	}
	if props != '' {
		props += ' '
	}
	tag := if isnil(v.tag) { v.tag_name } else { print_place(v.tag) }
	if !v.has_children {
		return 'JSX <${tag}${props}/>'
	}
	children := v.children.map('{' + print_place(it) + '}').join('')
	return 'JSX <${tag}${props}>${children}</${tag}>'
}

fn print_mutable_range(identifier &Identifier) string {
	// The scope's range, if there is a scope.
	range := if isnil(identifier.scope) { identifier.mutable_range } else { identifier.scope.range }
	return if range.end > range.start + 1 { '[${range.start}:${range.end}]' } else { '' }
}

pub fn print_place(place &Place) string {
	identifier := place.identifier
	reactive := if place.reactive { '{reactive}' } else { '' }
	return '${place.effect.text()} ${print_identifier(identifier)}${print_mutable_range(identifier)}${print_type(identifier.type_)}${reactive}'
}

pub fn print_identifier(id &Identifier) string {
	if isnil(id.scope) {
		return '${id.name.value}$${id.id}'
	}
	return '${id.name.value}$${id.id}_@${id.scope.id}'
}

// print_manual_memo_dependency prints a dependency of a useMemo: `props.a?.b`.
pub fn print_manual_memo_dependency(dep &ManualMemoDependency, name_only bool) string {
	mut text := if dep.root.is_global {
		dep.root.identifier_name
	} else if name_only {
		dep.root.value.identifier.name.value
	} else {
		print_identifier(dep.root.value.identifier)
	}
	return text + print_path(dep.path)
}

fn print_path(path []DependencyPathEntry) string {
	mut text := ''
	for entry in path {
		text += if entry.optional { '?.' } else { '.' }
		text += entry.property.text()
	}
	return text
}

pub fn print_type(t &Type) string {
	return match t.kind {
		.type_var {
			''
		}
		.object {
			if t.shape_id != '' { ':TObject<${t.shape_id}>' } else { ':TObject' }
		}
		.function {
			if t.shape_id == '' {
				':TFunction'
			} else {
				returned := print_type(t.return_)
				':TFunction<${t.shape_id}>()' + if returned != '' { ':  ${returned}' } else { '' }
			}
		}
		.primitive {
			':TPrimitive'
		}
		.phi {
			':TPhi'
		}
		.poly {
			':TPoly'
		}
		.property {
			':TProperty'
		}
		.object_method {
			':TObjectMethod'
		}
	}
}

pub fn print_source_location(loc SourceLocation) string {
	if loc.is_generated() {
		return 'generated'
	}
	return '${loc.start_line}:${loc.start_column}:${loc.end_line}:${loc.end_column}'
}

pub fn print_aliasing_effect(e &AliasingEffect) string {
	return match e.kind {
		.assign {
			'Assign ${print_identifier(e.into.identifier)} = ${print_identifier(e.from.identifier)}'
		}
		.alias, .maybe_alias, .capture, .immutable_capture {
			'${e.kind.text()} ${print_identifier(e.into.identifier)} <- ${print_identifier(e.from.identifier)}'
		}
		.create {
			'Create ${print_identifier(e.into.identifier)} = ${e.value_kind.text()}'
		}
		.create_from {
			'Create ${print_identifier(e.into.identifier)} = kindOf(${print_identifier(e.from.identifier)})'
		}
		.create_function {
			'Function ${print_identifier(e.into.identifier)} = Function captures=[${e.captures.map(print_identifier(it.identifier)).join(', ')}]'
		}
		.apply {
			mut callee := print_identifier(e.receiver.identifier)
			if e.receiver.identifier.id != e.function.identifier.id {
				callee += '.' + print_identifier(e.function.identifier)
			}
			args := e.args.map(match it.kind {
				.place { print_identifier(it.place.identifier) }
				.hole { ' ' }
				.spread { '...${print_identifier(it.place.identifier)}' }
			}).join(', ')
			mut signature := ''
			if !isnil(e.signature) {
				signature = '\n     ' + if isnil(e.signature.aliasing) {
					signature_json(e.signature)
				} else {
					print_aliasing_signature(e.signature.aliasing)
				}
			}
			'Apply ${print_identifier(e.into.identifier)} = ${callee}(${args})${signature}'
		}
		.freeze {
			'Freeze ${print_identifier(e.value.identifier)} ${e.reason.text()}'
		}
		.mutate, .mutate_conditionally, .mutate_transitive, .mutate_transitive_conditionally {
			assign := if e.kind == .mutate && e.assigns_current {
				' (assign `.current`)'
			} else {
				''
			}
			'${e.kind.text()} ${print_identifier(e.value.identifier)}${assign}'
		}
		.mutate_frozen, .mutate_global, .impure {
			'${e.kind.text()} ${print_identifier(e.place.identifier)} reason=${json_string(e.error.reason)}'
		}
		.render {
			'Render ${print_identifier(e.place.identifier)}'
		}
	}
}

pub fn print_aliasing_signature(s &AliasingSignature) string {
	mut text := 'function '
	if s.temporaries.len != 0 {
		text += '<' + s.temporaries.map('$' + it.identifier.id.str()).join(', ') + '>'
	}
	text += '(this=$' + s.receiver.str()
	for param in s.params {
		text += ', $' + param.str()
	}
	if s.rest != no_id {
		text += ', ...$' + s.rest.str()
	}
	text += '): $' + s.returns.str() + ':'
	for effect in s.effects {
		text += '\n  ' + print_aliasing_effect(effect)
	}
	return text
}

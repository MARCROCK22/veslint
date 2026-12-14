module react_compiler

// Port of PrintReactiveFunction.ts: the text of a reactive function. The bundle does not have it, the
// oracle takes it from the repository.

pub fn print_reactive_function_with_outlined(func &ReactiveFunction) string {
	mut w := ReactiveWriter{}
	w.function(func)
	for outlined in func.env.outlined_functions {
		w.write_line('\nfunction ' + print_function(outlined.func))
	}
	return w.complete()
}

pub fn print_reactive_function(func &ReactiveFunction) string {
	mut w := ReactiveWriter{}
	w.function(func)
	return w.complete()
}

pub fn print_reactive_scope_summary(scope &ReactiveScope) string {
	mut declarations := []string{}
	for _, decl in scope.declarations {
		// `{...decl.identifier, scope: decl.scope}`
		declarations << '${decl.identifier.name.value}$${decl.identifier.id}_@${decl.scope.id}'
	}
	mut text := 'scope @${scope.id} [${scope.range.start}:${scope.range.end}] dependencies=[${scope.dependencies.map(print_dependency(it)).join(', ')}] declarations=[${declarations.join(', ')}] reassignments=[${scope.reassignments.map(print_identifier(it)).join(',')}]'
	if scope.has_early_return {
		text += ' earlyReturn={id: ${print_identifier(scope.early_return_value.value)}, label: ${scope.early_return_value.label}}}'
	}
	return text
}

pub fn print_dependency(dep &ReactiveScopeDependency) string {
	return '${print_identifier(dep.identifier)}${print_type(dep.identifier.type_)}${print_path(dep.path)}_${print_source_location(dep.loc)}'
}

struct ReactiveWriter {
mut:
	out   []string
	line  string
	depth int
}

fn (mut w ReactiveWriter) complete() string {
	w.newline()
	return w.out.join('\n')
}

fn (mut w ReactiveWriter) newline() {
	line := js_trim_end(w.line)
	if line.len > 0 {
		w.out << line
	}
	w.line = ''
}

fn (mut w ReactiveWriter) write(s string) {
	if w.line.len == 0 && w.depth > 0 {
		w.line = '  '.repeat(w.depth)
	}
	w.line += s
}

fn (mut w ReactiveWriter) write_line(s string) {
	w.write(s)
	w.newline()
}

fn (mut w ReactiveWriter) function(func &ReactiveFunction) {
	w.write_line('function ${if func.id != '' { func.id } else { '<unknown>' }}(')
	w.depth++
	for param in func.params {
		w.write_line('${print_item(param)},')
	}
	w.depth--
	w.write_line(') {')
	w.block(func.body)
	w.write_line('}')
}

fn (mut w ReactiveWriter) block(statements []&ReactiveStatement) {
	w.depth++
	for statement in statements {
		w.statement(statement)
	}
	w.depth--
}

fn (mut w ReactiveWriter) instruction(instr &Instruction) {
	w.write('[${instr.id}] ')
	if !isnil(instr.lvalue) {
		w.write('${print_place(instr.lvalue)} = ')
	}
	w.value(instr.value)
	w.newline()
}

fn (mut w ReactiveWriter) statement(s &ReactiveStatement) {
	match s.kind {
		.instruction {
			w.instruction(s.instruction)
		}
		.scope, .pruned_scope {
			pruned := if s.kind == .pruned_scope { '<pruned> ' } else { '' }
			w.write_line('${pruned}${print_reactive_scope_summary(s.scope)} {')
			w.block(s.instructions)
			w.write_line('}')
		}
		.terminal {
			if s.has_label {
				w.write('bb${s.label.id}: ')
			}
			w.terminal(s.terminal)
		}
	}
}

fn (mut w ReactiveWriter) value(v &InstructionValue) {
	match v.kind {
		.conditional_expression {
			w.write_line('Ternary ')
			w.depth++
			w.value(v.test_value)
			w.write_line('? ')
			w.depth++
			w.value(v.consequent_value)
			w.depth--
			w.write_line(': ')
			w.depth++
			w.value(v.alternate_value)
			w.depth--
			w.depth--
			w.newline()
		}
		.logical_expression {
			w.write_line('Logical')
			w.depth++
			w.value(v.left_value)
			w.write('${v.operator} ')
			w.value(v.right_value)
			w.depth--
			w.newline()
		}
		.sequence_expression {
			w.write_line('Sequence')
			w.depth += 2
			for instr in v.instructions {
				w.instruction(instr)
			}
			w.write('[${v.id}] ')
			w.value(v.inner_value)
			w.depth -= 2
			w.newline()
		}
		.optional_expression {
			w.write('OptionalExpression optional=${v.optional}')
			w.newline()
			w.depth++
			w.value(v.inner_value)
			w.depth--
			w.newline()
		}
		else {
			lines := print_instruction_value(v).split('\n')
			if lines.len == 1 {
				w.write_line(lines[0])
			} else {
				w.depth++
				for line in lines {
					w.write_line(line)
				}
				w.depth--
			}
		}
	}
}

fn (mut w ReactiveWriter) indented_value(v &InstructionValue) {
	w.depth++
	w.value(v)
	w.depth--
}

fn (mut w ReactiveWriter) terminal(t &ReactiveTerminal) {
	match t.kind {
		.break_ {
			id := if t.id == no_id { '' } else { '[${t.id}]' }
			w.write_line('${id} break bb${t.target} (${t.target_kind})')
		}
		.continue_ {
			w.write_line('[${t.id}] continue bb${t.target} (${t.target_kind})')
		}
		.do_while {
			w.write_line('[${t.id}] do-while {')
			w.block(t.loop)
			w.write_line('} (')
			w.indented_value(t.test_value)
			w.write_line(')')
		}
		.while_ {
			w.write_line('[${t.id}] while (')
			w.indented_value(t.test_value)
			w.write_line(') {')
			w.block(t.loop)
			w.write_line('}')
		}
		.if_ {
			w.write_line('[${t.id}] if (${print_place(t.test)}) {')
			w.block(t.consequent)
			if t.has_alternate {
				w.write_line('} else {')
				w.block(t.alternate)
			}
			w.write_line('}')
		}
		.switch_ {
			w.write_line('[${t.id}] switch (${print_place(t.test)}) {')
			w.depth++
			for case_ in t.cases {
				prefix := if isnil(case_.test) {
					'default'
				} else {
					'case ${print_place(case_.test)}'
				}
				w.write_line('${prefix}: {')
				w.depth++
				w.block(case_.block)
				w.depth--
				w.write_line('}')
			}
			w.depth--
			w.write_line('}')
		}
		.for_ {
			w.write_line('[${t.id}] for (')
			w.depth++
			w.value(t.init_value)
			w.write_line(';')
			w.value(t.test_value)
			w.write_line(';')
			if !isnil(t.update_value) {
				w.value(t.update_value)
			}
			w.depth--
			w.write_line(') {')
			w.block(t.loop)
			w.write_line('}')
		}
		.for_of {
			w.write_line('[${t.id}] for-of (')
			w.depth++
			w.value(t.init_value)
			w.write_line(';')
			w.value(t.test_value)
			w.depth--
			w.write_line(') {')
			w.block(t.loop)
			w.write_line('}')
		}
		.for_in {
			w.write_line('[${t.id}] for-in (')
			w.indented_value(t.init_value)
			w.write_line(') {')
			w.block(t.loop)
			w.write_line('}')
		}
		.throw_ {
			w.write_line('[${t.id}] throw ${print_place(t.value)}')
		}
		.return_ {
			w.write_line('[${t.id}] return ${print_place(t.value)}')
		}
		.label {
			w.write_line('{')
			w.block(t.block)
			w.write_line('}')
		}
		.try_ {
			w.write_line('[${t.id}] try {')
			w.block(t.block)
			w.write('} catch ')
			if isnil(t.handler_binding) {
				w.write_line('{')
			} else {
				w.write_line('(${print_place(t.handler_binding)}) {')
			}
			w.block(t.handler)
			w.write_line('}')
		}
	}
}

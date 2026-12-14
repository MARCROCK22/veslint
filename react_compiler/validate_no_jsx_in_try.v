module react_compiler

// Port of ValidateNoJSXInTryStatement.ts: a try does not catch the errors of the components it has.

fn validate_no_jsx_in_try_statement(func &HIRFunction) []&Diagnostic {
	mut active := []int{} // the handlers of the open try statements
	mut errors := []&Diagnostic{}
	for id, block in func.body.blocks {
		active = active.filter(it != id)
		if active.len > 0 {
			for instr in block.instructions {
				if instr.value.kind in [.jsx_expression, .jsx_fragment] {
					errors << new_diagnostic(
						category:    .error_boundaries
						reason:      'Avoid constructing JSX within try/catch'
						description: 'React does not immediately render components when JSX is rendered, so any errors from this component will not be caught by the try/catch. To catch errors in rendering a given component, wrap that component in an error boundary. (https://react.dev/reference/react/Component#catching-rendering-errors-with-an-error-boundary)'
					).with(instr.value.loc, 'Avoid constructing JSX within try/catch')
				}
			}
		}
		if block.terminal.kind == .try_ {
			active << block.terminal.handler
		}
	}
	return errors
}

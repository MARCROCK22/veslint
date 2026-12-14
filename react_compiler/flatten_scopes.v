module react_compiler

// Ports of FlattenReactiveLoopsHIR.ts and FlattenScopesWithHooksOrUseHIR.ts: the scopes that cannot be
// memoized, because they are inside a loop or call a hook, are pruned.

// pruned is the same terminal of a scope, as a pruned scope or, when `kind` is .label, without it.
fn (t &Terminal) pruned(kind TerminalKind) &Terminal {
	return &Terminal{
		kind:        kind
		block:       t.block
		fallthrough: t.fallthrough
		id:          t.id
		loc:         t.loc
		scope:       if kind == .label { unsafe { &ReactiveScope(nil) } } else { t.scope }
	}
}

fn flatten_reactive_loops_hir(func &HIRFunction) {
	mut active_loops := []int{}
	for _, block in func.body.blocks {
		active_loops = active_loops.filter(it != block.id)
		match block.terminal.kind {
			.do_while, .for_, .for_in, .for_of, .while_ {
				active_loops << block.terminal.fallthrough
			}
			.scope {
				if active_loops.len > 0 {
					mut b := unsafe { block }
					b.terminal = block.terminal.pruned(.pruned_scope)
				}
			}
			else {}
		}
	}
}

struct ActiveScopeBlock {
	block       int
	fallthrough int
}

fn flatten_scopes_with_hooks_or_use_hir(func &HIRFunction) ! {
	mut active := []ActiveScopeBlock{}
	mut prune := []int{}
	for _, block in func.body.blocks {
		active = active.filter(it.fallthrough != block.id)
		for instr in block.instructions {
			value := instr.value
			if value.kind !in [.method_call, .call_expression] {
				continue
			}
			callee := if value.kind == .method_call { value.property } else { value.callee }
			if get_hook_kind(func.env, callee.identifier)! != .none_
				|| is_use_operator(callee.identifier) {
				prune << active.map(it.block)
				active.clear()
			}
		}
		if block.terminal.kind == .scope {
			active << ActiveScopeBlock{
				block:       block.id
				fallthrough: block.terminal.fallthrough
			}
		}
	}
	for id in prune {
		mut block := func.body.block(id)
		terminal := block.terminal
		if terminal.kind != .scope {
			return invariant_error('Expected block to have a scope terminal', 'Expected block bb${block.id} to end in a scope terminal',
				terminal.loc)
		}
		body := func.body.block(terminal.block)
		// A scope that is only the hook's call needs nothing: the label goes in a later pass.
		only_call := body.instructions.len == 1 && body.terminal.kind == .goto_
			&& body.terminal.block == terminal.fallthrough
		block.terminal = terminal.pruned(if only_call {
			TerminalKind.label
		} else {
			TerminalKind.pruned_scope
		})
	}
}

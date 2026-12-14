module react_compiler

// Port of PruneUnusedLabelsHIR.ts: a label that nothing breaks to, and that only goes on after its
// block, joins the block before it, its own and the next one.

struct UnusedLabel {
	label       int
	next        int
	fallthrough int
}

fn prune_unused_labels_hir(mut func HIRFunction) ! {
	mut merged := []UnusedLabel{}
	for id, block in func.body.blocks {
		terminal := block.terminal
		if terminal.kind != .label {
			continue
		}
		next := func.body.block(terminal.block)
		fallthrough := func.body.block(terminal.fallthrough)
		if next.terminal.kind == .goto_ && next.terminal.goto_variant == .break_
			&& next.terminal.block == terminal.fallthrough && next.kind == .block
			&& fallthrough.kind == .block {
			merged << UnusedLabel{id, terminal.block, terminal.fallthrough}
		}
	}
	mut rewrites := map[int]int{}
	for item in merged {
		label_id := rewrites[item.label] or { item.label }
		mut label := func.body.block(label_id)
		next := func.body.block(item.next)
		fallthrough := func.body.block(item.fallthrough)
		if next.phis.len != 0 || fallthrough.phis.len != 0 {
			return invariant_error('Unexpected phis when merging label blocks', '', label.terminal.loc)
		}
		if next.preds.len != 1 || fallthrough.preds.len != 1 || item.label !in next.preds
			|| item.next !in fallthrough.preds {
			return invariant_error('Unexpected block predecessors when merging label blocks', '',
				label.terminal.loc)
		}
		label.instructions << next.instructions
		label.instructions << fallthrough.instructions
		label.terminal = fallthrough.terminal
		func.body.blocks.delete(item.next)
		func.body.blocks.delete(item.fallthrough)
		rewrites[item.fallthrough] = label_id
	}
	if rewrites.len == 0 {
		return
	}
	for _, mut block in func.body.blocks {
		for i := 0; i < block.preds.len; {
			rewritten := rewrites[block.preds[i]] or {
				i++
				continue
			}
			block.preds.delete(i)
			block.add_pred(rewritten)
		}
	}
}

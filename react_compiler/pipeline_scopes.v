module react_compiler

// The second half of Pipeline.ts: the passes on the reactive scopes, from the first one after
// InferReactiveScopeVariables.

fn (mut env Environment) compile_scopes(mut hir HIRFunction) ! {
	fbt_operands := memoize_fbt_and_macro_operands_in_same_scope(hir)
	env.log_hir('MemoizeFbtAndMacroOperandsInSameScope', hir)
	if env.config.enable_name_anonymous_functions {
		name_anonymous_functions(hir)!
		env.log_hir('NameAnonymousFunctions', hir)
	}
	if env.config.enable_function_outlining {
		outline_functions(hir, fbt_operands)!
		env.log_hir('OutlineFunctions', hir)
	}
	align_method_call_scopes(hir)
	env.log_hir('AlignMethodCallScopes', hir)
	align_object_method_scopes(hir)!
	env.log_hir('AlignObjectMethodScopes', hir)
	prune_unused_labels_hir(mut hir)!
	env.log_hir('PruneUnusedLabelsHIR', hir)
	align_reactive_scopes_to_block_scopes_hir(hir)!
	env.log_hir('AlignReactiveScopesToBlockScopesHIR', hir)
	merge_overlapping_reactive_scopes_hir(hir)
	env.log_hir('MergeOverlappingReactiveScopesHIR', hir)
	assert_valid_block_nesting(hir)!
	build_reactive_scope_terminals_hir(mut hir)!
	env.log_hir('BuildReactiveScopeTerminalsHIR', hir)
	assert_valid_block_nesting(hir)!
	flatten_reactive_loops_hir(hir)
	env.log_hir('FlattenReactiveLoopsHIR', hir)
	flatten_scopes_with_hooks_or_use_hir(hir)!
	env.log_hir('FlattenScopesWithHooksOrUseHIR', hir)
	assert_terminal_successors_exist(hir)!
	assert_terminal_preds_exist(hir)!
	propagate_scope_dependencies_hir(hir)!
	env.log_hir('PropagateScopeDependenciesHIR', hir)
}

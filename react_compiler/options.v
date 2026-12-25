module react_compiler

import json2
import jsregexp

// Port of Options.ts and of the schema of Environment.ts: the options of the compiler, with the values
// the rules of eslint-plugin-react-hooks give it (RunReactCompiler.ts) as defaults. An option of a rule
// (`context.options[0]`) replaces them.

pub enum CompilationMode {
	infer
	annotation
	syntax
	all
	unknown // any other value: upstream throws at the first function without an opt-in directive
}

pub enum PanicThreshold {
	none_
	critical_errors
	all_errors
}

// ExhaustiveEffectDependencies is validateExhaustiveEffectDependencies.
pub enum ExhaustiveEffectDependencies {
	off
	all
	missing_only
	extra_only
}

// EnvironmentConfig has the flags of the compiler that its analysis reads in lint mode, with upstream's
// names in snake_case. README.md lists the ones that are not supported.
pub struct EnvironmentConfig {
pub mut:
	enable_preserve_existing_memoization_guarantees   bool = true
	validate_preserve_existing_memoization_guarantees bool = true
	validate_exhaustive_memoization_dependencies      bool = true
	validate_exhaustive_effect_dependencies           ExhaustiveEffectDependencies
	enable_optional_dependencies                      bool = true
	enable_name_anonymous_functions                   bool
	validate_hooks_usage                              bool = true
	validate_ref_access_during_render                 bool = true
	validate_no_set_state_in_render                   bool = true
	enable_use_keyed_state                            bool
	validate_no_set_state_in_effects                  bool = true
	validate_no_derived_computations_in_effects       bool = true
	validate_no_derived_computations_in_effects_exp   bool
	validate_no_jsx_in_try_statements                 bool = true
	validate_static_components                        bool = true
	validate_capitalized_calls                        bool = true // validateNoCapitalizedCalls is not null
	capitalized_calls_allowed                         []string // validateNoCapitalizedCalls
	validate_blocklisted_imports                      []string
	validate_no_impure_functions_in_render            bool = true
	validate_no_freezing_known_mutable_functions      bool = true
	enable_assume_hooks_follow_rules_of_react         bool = true
	enable_transitively_freeze_function_expressions   bool = true
	enable_function_outlining                         bool = true
	assert_valid_mutable_ranges                       bool
	enable_custom_type_definition_for_reanimated      bool
	enable_treat_ref_like_identifiers_as_refs         bool = true
	enable_treat_set_identifiers_as_state_setters     bool
	validate_no_void_use_memo                         bool = true
	enable_allow_set_state_from_refs_in_effects       bool = true
	enable_verbose_no_set_state_in_effect             bool
	custom_macros                                     []string
}

pub struct Options {
pub mut:
	compilation_mode          CompilationMode
	panic_threshold           PanicThreshold
	environment               EnvironmentConfig
	dynamic_gating            bool // dynamicGating is not null
	has_eslint_suppression    bool
	eslint_suppression_rules  []string
	flow_suppressions         bool
	ignore_use_no_forget      bool
	has_sources               bool // `sources` is an array; without it, all but node_modules
	sources                   []string
	enable_reanimated_check   bool = true
	has_custom_opt_out        bool
	custom_opt_out_directives []string
	target                    string = '19'
	// trace makes ProgramContext.dump the text of the IR after every pass, as the oracle's.
	trace bool
	// assume_react_code skips the check of the names of the file (may_contain_react_code).
	assume_react_code bool
}

// reads_comments: the options look for the comments that suppress rules.
pub fn (o &Options) reads_comments() bool {
	return o.flow_suppressions || !o.environment.validate_exhaustive_memoization_dependencies
		|| !o.environment.validate_hooks_usage
}

// parse_options gives the options of a rule: `context.options`, whose first item is an object. Unknown options
// are ignored, as upstream does, and so is a value of another type (upstream throws, and ESLint stops).
pub fn parse_options(given []json2.Any) Options {
	mut o := Options{}
	if given.len == 0 {
		return o
	}
	any := given[0]
	if any !is map[string]json2.Any {
		return o
	}
	for key, v in any as map[string]json2.Any {
		match key {
			'compilationMode' {
				o.compilation_mode = match lowercase(v) {
					'annotation' { CompilationMode.annotation }
					'syntax' { CompilationMode.syntax }
					'all' { CompilationMode.all }
					'infer' { CompilationMode.infer }
					else { CompilationMode.unknown }
				}
			}
			'panicThreshold' {
				o.panic_threshold = match lowercase(v) {
					'all_errors' { PanicThreshold.all_errors }
					'critical_errors' { PanicThreshold.critical_errors }
					else { PanicThreshold.none_ }
				}
			}
			'dynamicGating' {
				o.dynamic_gating = v is map[string]json2.Any
			}
			'eslintSuppressionRules' {
				if v is []json2.Any {
					o.has_eslint_suppression = true
					o.eslint_suppression_rules = strings_of(v)
				}
			}
			'flowSuppressions' {
				o.flow_suppressions = truth(v, false)
			}
			'ignoreUseNoForget' {
				o.ignore_use_no_forget = truth(v, false)
			}
			'sources' {
				if v is []json2.Any {
					o.has_sources = true
					o.sources = strings_of(v)
				}
			}
			'enableReanimatedCheck' {
				o.enable_reanimated_check = truth(v, true)
			}
			'customOptOutDirectives' {
				if v is []json2.Any {
					o.has_custom_opt_out = true
					o.custom_opt_out_directives = strings_of(v)
				}
			}
			'target' {
				if v is string {
					o.target = v
				}
			}
			'environment' {
				if v is map[string]json2.Any {
					o.environment.read(v)
				}
			}
			else {}
		}
	}
	return o
}

fn lowercase(v json2.Any) string {
	return if v is string { jsregexp.lower_case(v) } else { '' }
}

fn truth(v json2.Any, default_value bool) bool {
	return if v is bool { v } else { default_value }
}

fn strings_of(v json2.Any) []string {
	mut items := []string{}
	if v is []json2.Any {
		for item in v {
			if item is string {
				items << item
			}
		}
	}
	return items
}

fn (mut c EnvironmentConfig) read(values map[string]json2.Any) {
	for key, v in values {
		match key {
			'enablePreserveExistingMemoizationGuarantees' {
				c.enable_preserve_existing_memoization_guarantees = truth(v, true)
			}
			'validatePreserveExistingMemoizationGuarantees' {
				c.validate_preserve_existing_memoization_guarantees = truth(v, true)
			}
			'validateExhaustiveMemoizationDependencies' {
				c.validate_exhaustive_memoization_dependencies = truth(v, true)
			}
			'validateExhaustiveEffectDependencies' {
				c.validate_exhaustive_effect_dependencies = match if v is string { v } else { '' } {
					'all' { ExhaustiveEffectDependencies.all }
					'missing-only' { ExhaustiveEffectDependencies.missing_only }
					'extra-only' { ExhaustiveEffectDependencies.extra_only }
					else { ExhaustiveEffectDependencies.off }
				}
			}
			'enableOptionalDependencies' {
				c.enable_optional_dependencies = truth(v, true)
			}
			'enableNameAnonymousFunctions' {
				c.enable_name_anonymous_functions = truth(v, false)
			}
			'validateHooksUsage' {
				c.validate_hooks_usage = truth(v, true)
			}
			'validateRefAccessDuringRender' {
				c.validate_ref_access_during_render = truth(v, true)
			}
			'validateNoSetStateInRender' {
				c.validate_no_set_state_in_render = truth(v, true)
			}
			'enableUseKeyedState' {
				c.enable_use_keyed_state = truth(v, false)
			}
			'validateNoSetStateInEffects' {
				c.validate_no_set_state_in_effects = truth(v, true)
			}
			'validateNoDerivedComputationsInEffects' {
				c.validate_no_derived_computations_in_effects = truth(v, true)
			}
			'validateNoDerivedComputationsInEffects_exp' {
				c.validate_no_derived_computations_in_effects_exp = truth(v, false)
			}
			'validateNoJSXInTryStatements' {
				c.validate_no_jsx_in_try_statements = truth(v, true)
			}
			'validateStaticComponents' {
				c.validate_static_components = truth(v, true)
			}
			'validateNoCapitalizedCalls' {
				c.validate_capitalized_calls = v is []json2.Any
				c.capitalized_calls_allowed = strings_of(v)
			}
			'validateBlocklistedImports' {
				c.validate_blocklisted_imports = strings_of(v)
			}
			'validateNoImpureFunctionsInRender' {
				c.validate_no_impure_functions_in_render = truth(v, true)
			}
			'validateNoFreezingKnownMutableFunctions' {
				c.validate_no_freezing_known_mutable_functions = truth(v, true)
			}
			'enableAssumeHooksFollowRulesOfReact' {
				c.enable_assume_hooks_follow_rules_of_react = truth(v, true)
			}
			'enableTransitivelyFreezeFunctionExpressions' {
				c.enable_transitively_freeze_function_expressions = truth(v, true)
			}
			'enableFunctionOutlining' {
				c.enable_function_outlining = truth(v, true)
			}
			'assertValidMutableRanges' {
				c.assert_valid_mutable_ranges = truth(v, false)
			}
			'enableCustomTypeDefinitionForReanimated' {
				c.enable_custom_type_definition_for_reanimated = truth(v, false)
			}
			'enableTreatRefLikeIdentifiersAsRefs' {
				c.enable_treat_ref_like_identifiers_as_refs = truth(v, true)
			}
			'enableTreatSetIdentifiersAsStateSetters' {
				c.enable_treat_set_identifiers_as_state_setters = truth(v, false)
			}
			'validateNoVoidUseMemo' {
				c.validate_no_void_use_memo = truth(v, true)
			}
			'enableAllowSetStateFromRefsInEffects' {
				c.enable_allow_set_state_from_refs_in_effects = truth(v, true)
			}
			'enableVerboseNoSetStateInEffect' {
				c.enable_verbose_no_set_state_in_effect = truth(v, false)
			}
			'customMacros' {
				c.custom_macros = strings_of(v)
			}
			else {}
		}
	}
}

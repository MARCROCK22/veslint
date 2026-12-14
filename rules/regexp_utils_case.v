module rules

import refa
import regexp_ast

// isCaseVariant of utils/regexp-ast/case-variation.ts of eslint-plugin-regexp 3.3.3: whether the `i`
// flag changes what an element of a pattern matches.

// RxCaseAnalysis is the analysis of a pattern with the `i` flag and without it.
struct RxCaseAnalysis {
	a     &regexp_ast.Analysis
	set   &regexp_ast.Analysis
	unset &regexp_ast.Analysis
}

fn (mut c Checker) rx_case_analysis(a &regexp_ast.Analysis) RxCaseAnalysis {
	mut tables := c.rx_tables()
	other := regexp_ast.new_analysis(a.ast, refa.Flags{
		...a.flags
		ignore_case: !a.flags.ignore_case
	}, mut tables)
	return RxCaseAnalysis{
		a:     a
		set:   if a.flags.ignore_case { a } else { other }
		unset: if a.flags.ignore_case { other } else { a }
	}
}

fn (v &RxCaseAnalysis) sets_differ(node int) bool {
	return !v.set.to_unicode_set(node).equals(v.unset.to_unicode_set(node))
}

fn (v &RxCaseAnalysis) class_element_varies(node int, whole_class bool) bool {
	n := v.a.node(node)
	match n.kind {
		.character {
			return v.set.to_char_set(node).size() != 1
		}
		.character_class_range {
			return !v.set.to_char_set(node).equals(v.unset.to_char_set(node))
		}
		.character_set {
			return match n.set_kind {
				.word { v.a.flags.is_unicode() }
				.property { v.sets_differ(node) }
				else { false }
			}
		}
		.character_class {
			return if whole_class {
				v.sets_differ(node)
			} else {
				n.elements.any(v.class_element_varies(it, whole_class))
			}
		}
		.expression_character_class {
			return v.class_element_varies(n.expression, whole_class)
		}
		.class_string_disjunction {
			return if whole_class {
				v.sets_differ(node)
			} else {
				n.alternatives.any(v.class_element_varies(it, whole_class))
			}
		}
		.string_alternative {
			return n.elements.any(v.class_element_varies(it, whole_class))
		}
		else {
			return v.sets_differ(node)
		}
	}
}

// is_case_variant ports isCaseVariant; with whole_class false a character class varies when one of its
// elements does.
fn (v &RxCaseAnalysis) is_case_variant(element int, whole_class bool) bool {
	a := v.a
	return a.some_descendant_into(element, fn [v, a, element, whole_class] (d int) bool {
		n := a.node(d)
		match n.kind {
			.assertion {
				return a.flags.is_unicode() && n.assertion_kind == .word
			}
			.backreference {
				// The groups inside the element are looked at by themselves.
				outside := n.resolved.filter(rx_is_before_backreference(a, d, it)
					&& !a.has_descendant(element, it))
				return outside.len > 0 && !a.is_empty_backreference(d)
					&& outside.any(v.is_case_variant(it, true))
			}
			.character, .character_class_range, .character_set, .character_class,
			.expression_character_class, .class_intersection, .class_subtraction,
			.class_string_disjunction, .string_alternative {
				return v.class_element_varies(d, whole_class)
			}
			else {
				return false
			}
		}
	}, fn [a] (d int) bool {
		return a.kind(d) !in [.character_class, .character_class_range, .expression_character_class,
			.class_string_disjunction]
	})
}

// rx_is_before_backreference ports getReferencedGroupsFromBackreference: the group is not around the
// backreference nor in another alternative.
fn rx_is_before_backreference(a &regexp_ast.Analysis, back int, group int) bool {
	closest := a.closest_ancestor(back, group)
	return closest != group && a.kind(closest) == .alternative
}

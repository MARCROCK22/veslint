module rules

import estree
import json2

// Port of the `jsx-a11y/label-has-for` rule of eslint-plugin-jsx-a11y 6.10.2 (deprecated): a label has
// its control inside, or its id.

// jlhf_has_nested is validateNesting: a control is somewhere under the element.
fn jlhf_has_nested(t &estree.EsTree, element int) bool {
	for child in t.list(element, .children) or { []int{} } {
		if t.typ(child) == .jsx_element {
			name := rh_child(t, rh_child(t, child, .opening_element), .name)
			if rh_is(t, name, .jsx_identifier) && rh_name(t, name) in ['input', 'textarea', 'select'] {
				return true
			}
		}
		if jlhf_has_nested(t, child) {
			return true
		}
	}
	return false
}

// jlhf_is_valid is validate.
fn (mut c Checker) jlhf_is_valid(r &JxaRule, node int, required string) !bool {
	if rea_flag(r.options, 'allowChildren', false) {
		return c.jxa_has_accessible_child(r.t, r.t.nodes[node].parent, r.f.settings)
	}
	if required == 'nesting' {
		return jlhf_has_nested(r.t, r.t.nodes[node].parent)
	}
	return c.jxa_has_label_id(r, node)
}

fn jlhf_check(mut c Checker, mut r JxaRule, node int) ! {
	tag := c.jxa_tag(mut r, node)!
	if tag != 'label' && tag !in r.jxa_list('components') {
		return
	}
	required := r.options['required'] or { json2.Any(json2.null) }
	if required is string {
		if required != '' && !c.jlhf_is_valid(r, node, required)! {
			c.jxa_report(mut r, node, 'Form label must have the following type of associated control: ${required}')
		}
		if required != '' {
			return
		}
	}
	mut kinds := ['nesting', 'id']
	mut every := true
	if required is map[string]json2.Any {
		some := required['some'] or { json2.Any(json2.null) }
		every = some !is []json2.Any
		kinds = jau_json_strings(if every {
			required['every'] or { json2.Any(json2.null) }
		} else {
			some
		})
	}
	mut valid := 0
	for kind in kinds {
		if c.jlhf_is_valid(r, node, kind)! {
			valid++
		}
	}
	if (every && valid < kinds.len) || (!every && valid == 0) {
		amount := if every { 'ALL' } else { 'ANY' }
		c.jxa_report(mut r, node, 'Form label must have ${amount} of the following types of associated control: ${kinds.join(', ')}')
	}
}

fn (mut c Checker) lint_jsx_a11y_label_has_for(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_label_has_for, root, abs_path, jlhf_check, mut stats)
}

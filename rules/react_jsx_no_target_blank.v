module rules

import estree
import json2
import time

// Port of the `react/jsx-no-target-blank` rule of eslint-plugin-react 7.37.5: a link, or a form
// with the option `forms`, that opens another site in a new tab has `rel="noreferrer"`.

const rtb_messages = {
	'noTargetBlankWithoutNoreferrer': 'Using target="_blank" without rel="noreferrer" (which implies rel="noopener") is a security risk in older browsers: see https://mathiasbynens.github.io/rel-noopener/#recommendations'
	'noTargetBlankWithoutNoopener':   'Using target="_blank" without rel="noreferrer" or rel="noopener" (the former implies the latter and is preferred due to wider support) is a security risk: see https://mathiasbynens.github.io/rel-noopener/#recommendations'
}

struct RtbOptions {
	allow_referrer bool
	warn_on_spread bool
	dynamic_links  bool
	forms          bool
}

// rtb_options reads the options; the rule has an option `links` that it does not use.
fn rtb_options(options []json2.Any) !RtbOptions {
	o := option_object(react_jsx_no_target_blank, options, ['allowReferrer', 'enforceDynamicLinks',
		'warnOnSpreadAttributes', 'links', 'forms'])!
	o.bool_value('links')!
	return RtbOptions{
		allow_referrer: o.bool_value('allowReferrer')!
		warn_on_spread: o.bool_value('warnOnSpreadAttributes')!
		dynamic_links:  o.string_value('enforceDynamicLinks', ['always', 'never'])! != 'never'
		forms:          o.bool_value('forms')!
	}
}

fn rtb_check_options(options []json2.Any) ! {
	rtb_options(options)!
}

// rtb_last_index is findLastIndex of the attributes with one of those names, -1 for none.
fn rtb_last_index(t &estree.EsTree, attributes []int, names []string) int {
	for i := attributes.len - 1; i >= 0; i-- {
		name := rh_name(t, rh_child(t, attributes[i], .name))
		if name != '' && name in names {
			return i
		}
	}
	return -1
}

// rtb_string is `node.value` of a Literal that is a string.
fn rtb_string(t &estree.EsTree, node int) ?string {
	if !rh_is(t, node, .literal) {
		return none
	}
	return t.string_of(node, .value)
}

fn rtb_is_blank(value string) bool {
	return vue_js_to_lower(value) == '_blank'
}

// rtb_branch_is_blank is the test of a branch of a conditional: what is a literal, truthy and not a
// string has no toLowerCase, and ESLint stops.
fn rtb_branch_is_blank(t &estree.EsTree, node int) !bool {
	if !rh_is(t, node, .literal) {
		return false
	}
	value := t.get(node, .value)
	return match value {
		string { rtb_is_blank(value) }
		f64, bool {
			if rtb_is_falsy(value) { false } else { error('toLowerCase is not a function') }
		}
		estree.Null { false }
		estree.BigIntValue {
			if value.digits == '0' { false } else { error('toLowerCase is not a function') }
		}
		else { error('toLowerCase is not a function') }
	}
}

fn rtb_is_falsy(value estree.Value) bool {
	return match value {
		f64 { value == 0 }
		bool { !value }
		else { false }
	}
}

// rtb_possibly_blank is attributeValuePossiblyBlank.
fn rtb_possibly_blank(t &estree.EsTree, attribute int) !bool {
	value := rh_child(t, attribute, .value)
	if text := rtb_string(t, value) {
		return rtb_is_blank(text)
	}
	if !rh_is(t, value, .jsx_expression_container) {
		return false
	}
	expression := rh_child(t, value, .expression)
	if text := rtb_string(t, expression) {
		return rtb_is_blank(text)
	}
	if rh_is(t, expression, .conditional_expression) {
		return rtb_branch_is_blank(t, rh_child(t, expression, .alternate))!
			|| rtb_branch_is_blank(t, rh_child(t, expression, .consequent))!
	}
	return false
}

// rtb_is_external is `/^(?:\w+:|\/\/)/.test(text)`.
fn rtb_is_external(text string) bool {
	if text.starts_with('//') {
		return true
	}
	mut i := 0
	for i < text.len && (text[i].is_alnum() || text[i] == `_`) {
		i++
	}
	return i > 0 && i < text.len && text[i] == `:`
}

// rtb_has_external_link is hasExternalLink.
fn rtb_has_external_link(t &estree.EsTree, attributes []int, names []string, warn_on_spread bool, spread int) bool {
	link := rtb_last_index(t, attributes, names)
	if link >= 0 {
		if text := rtb_string(t, rh_child(t, attributes[link], .value)) {
			if rtb_is_external(text) {
				return true
			}
		}
	}
	return warn_on_spread && link < spread
}

// rtb_has_dynamic_link is hasDynamicLink.
fn rtb_has_dynamic_link(t &estree.EsTree, attributes []int, names []string) bool {
	return attributes.any(rh_name(t, rh_child(t, it, .name)) in names
		&& rh_is(t, rh_child(t, it, .value), .jsx_expression_container))
}

// rtb_is_secure: the value of `rel` has `noreferrer`, or `noopener` when it is enough. What is not
// a string has none.
fn rtb_is_secure(value ?string, allow_referrer bool) bool {
	tags := vue_js_to_lower(value or { return false }).split(' ')
	return 'noreferrer' in tags || (allow_referrer && 'noopener' in tags)
}

// rtb_rel_is_secure is hasSecureRel; an error is an exception of the rule.
fn rtb_rel_is_secure(t &estree.EsTree, attributes []int, allow_referrer bool, warn_on_spread bool, spread int) !bool {
	rel := rtb_last_index(t, attributes, ['rel'])
	if rel < 0 || (warn_on_spread && rel < spread) {
		return false
	}
	value := rh_child(t, attributes[rel], .value)
	if !rh_is(t, value, .jsx_expression_container) {
		return rtb_is_secure(rtb_string(t, value), allow_referrer)
	}
	expression := rh_child(t, value, .expression)
	if rh_is(t, expression, .template_literal) {
		quasis := t.list(expression, .quasis) or { []int{} }
		cooked := t.get(quasis[0], .value)
		if cooked is estree.TemplateValue {
			return cooked.has_cooked && rtb_is_secure(cooked.cooked, allow_referrer)
		}
		return false
	}
	if !rh_is(t, expression, .conditional_expression) {
		return rtb_is_secure(rtb_string(t, expression), allow_referrer)
	}
	branches := [rtb_string(t, rh_child(t, expression, .consequent)),
		rtb_string(t, rh_child(t, expression, .alternate))]
	target := rtb_last_index(t, attributes, ['target'])
	target_value := if target < 0 { -1 } else { rh_child(t, attributes[target], .value) }
	if target_value < 0 {
		return error("Cannot read properties of undefined (reading 'type')")
	}
	target_expression := if rh_is(t, target_value, .jsx_expression_container) {
		rh_child(t, target_value, .expression)
	} else {
		-1
	}
	// The same name, or no name in either, is taken for the same test.
	if rh_is(t, target_expression, .conditional_expression)
		&& rh_name(t, rh_child(t, target_expression, .test)) == rh_name(t, rh_child(t, expression, .test)) {
		for i, key in [estree.Key.consequent, .alternate] {
			if rtb_string(t, rh_child(t, target_expression, key)) or { '' } == '_blank' {
				return rtb_is_secure(branches[i], allow_referrer)
			}
		}
		return false
	}
	return rtb_is_secure(branches[0], allow_referrer) && rtb_is_secure(branches[1], allow_referrer)
}

// rtb_rel_with_noreferrer is the new value of a `rel`.
fn rtb_rel_with_noreferrer(value string) string {
	mut parts := value.split('noreferrer').filter(it != '')
	parts << 'noreferrer'
	return '"${parts.join(' ')}"'
}

// rtb_fix is the fix of a link, none for null.
fn rtb_fix(t &estree.EsTree, attributes []int, target int, spread int, allow_referrer bool) ?Fix {
	mut rel := -1
	for attribute in attributes {
		if rh_name(t, rh_child(t, attribute, .name)) == 'rel' {
			rel = attribute
			break
		}
	}
	if target < spread || (spread >= 0 && rel < 0) {
		return none
	}
	text := if allow_referrer { 'noopener' } else { 'noreferrer' }
	if rel < 0 {
		end := t.nodes[attributes.last()].end
		return Fix{
			start: end
			end:   end
			text:  ' rel="${text}"'
		}
	}
	value := rh_child(t, rel, .value)
	if value < 0 {
		end := t.nodes[rel].end
		return Fix{
			start: end
			end:   end
			text:  '="${text}"'
		}
	}
	mut replaced := value
	mut new_text := '"noreferrer"'
	if written := rtb_string(t, value) {
		new_text = rtb_rel_with_noreferrer(written)
	} else {
		expression := rh_child(t, value, .expression)
		if !rh_is(t, value, .jsx_expression_container) || !rh_is(t, expression, .literal) {
			return none
		}
		if written := rtb_string(t, expression) {
			replaced = expression
			new_text = rtb_rel_with_noreferrer(written)
		}
	}
	return Fix{
		start: t.nodes[replaced].start
		end:   t.nodes[replaced].end
		text:  new_text
	}
}

fn (mut c Checker) lint_react_jsx_no_target_blank(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	o := rtb_options(c.rule_options(react_jsx_no_target_blank))!
	links := c.rea_link_components('linkComponents', 'a', 'linkAttribute', 'href')
	forms := c.rea_link_components('formComponents', 'form', 'formAttribute', 'action')
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return [] }
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_opening_element {
			continue
		}
		name := rh_name(t, rh_child(t, node, .name))
		if name == '' || (name !in links && name !in forms) {
			continue
		}
		stats.checked++
		attributes := jau_attributes(t, node)
		target := rtb_last_index(t, attributes, ['target'])
		mut spread := -1
		for i, attribute in attributes {
			if t.typ(attribute) == .jsx_spread_attribute {
				spread = i
			}
		}
		blank := target >= 0 && rtb_possibly_blank(t, attributes[target]) or { return [] }
		if !blank && !(o.warn_on_spread && spread >= 0) {
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: if o.allow_referrer {
				'noTargetBlankWithoutNoopener'
			} else {
				'noTargetBlankWithoutNoreferrer'
			}
		}
		if addresses := links[name] {
			if (rtb_has_external_link(t, attributes, addresses, o.warn_on_spread, spread)
				|| (o.dynamic_links && rtb_has_dynamic_link(t, attributes, addresses)))
				&& !(rtb_rel_is_secure(t, attributes, o.allow_referrer, o.warn_on_spread, spread) or {
					return []
				}) {
				if fix := rtb_fix(t, attributes, target, spread, o.allow_referrer) {
					findings << Finding{
						...finding
						has_fix: true
						fix:     fix
					}
				} else {
					findings << finding
				}
			}
		}
		if addresses := forms[name] {
			if !o.forms || rtb_rel_is_secure(t, attributes, false, false, -1) or { return [] } {
				continue
			}
			if rtb_has_external_link(t, attributes, addresses, false, -1)
				|| (o.dynamic_links && rtb_has_dynamic_link(t, attributes, addresses)) {
				findings << finding
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

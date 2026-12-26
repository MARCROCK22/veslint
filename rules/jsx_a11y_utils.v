module rules

import estree
import json2
import math
import time

// Helpers shared by the ports of the `jsx-a11y/*` rules of eslint-plugin-jsx-a11y 6.10.2 (its
// src/util, prefix jxa_), on jsx_ast_utils.v; the tables of aria-query and axobject-query are in
// jsx_a11y_tables.v. An error is an exception of the rule: ESLint stops at it, and the rule gives
// no findings for the file.

// JxaFile is what the rules share of the file.
struct JxaFile {
	t        &estree.EsTree
	settings JxaSettings
	// openings are the JSXOpeningElements and attributes the JSXAttributes, in the order of the code.
	openings   []int
	attributes []int
mut:
	types map[int]JsAny // the elementType of each opening element that was asked for
}

// JxaRule is the run of a rule on a file.
struct JxaRule {
	t       &estree.EsTree
	options map[string]json2.Any
mut:
	f          &JxaFile
	findings   []Finding
	globs      []ReaGlob // of the rules with patterns in their options
	last_index int       // `lastIndex` of the regular expression of accessible-emoji
}

// JxaCheck is what a rule does at a node of the type it visits.
type JxaCheck = fn (mut c Checker, mut r JxaRule, node int) !

fn (mut c Checker) jxa_file(root C.vt_node, abs_path string) ?&JxaFile {
	if c.file_jxa != unsafe { nil } {
		return c.file_jxa
	}
	t := c.es_tree(root, abs_path)?
	mut openings := []int{}
	mut attributes := []int{}
	for step in t.steps() {
		if step.leave {
			continue
		}
		match t.typ(step.node) {
			.jsx_opening_element { openings << step.node }
			.jsx_attribute { attributes << step.node }
			else {}
		}
	}
	c.file_jxa = &JxaFile{
		t:          t
		settings:   c.jxa_settings()
		openings:   openings
		attributes: attributes
	}
	return c.file_jxa
}

// jxa_rule is the run of a rule on the file, none when the file has syntax errors.
fn (mut c Checker) jxa_rule(rule string, root C.vt_node, abs_path string) ?JxaRule {
	f := c.jxa_file(root, abs_path)?
	return JxaRule{
		t:       f.t
		options: rea_options(c.rule_options(rule))
		f:       f
	}
}

// jxa_run gives the findings of a rule: `check` at each one of the nodes.
fn (mut c Checker) jxa_run(mut r JxaRule, nodes []int, check JxaCheck, mut stats Stats) []Finding {
	sw := time.new_stopwatch()
	for node in nodes {
		stats.checked++
		check(mut c, mut r, node) or { return [] }
	}
	stats.eval_ms += ms(sw.elapsed())
	return r.findings
}

// jxa_openings is a rule without preparation on the opening elements.
fn (mut c Checker) jxa_openings(rule string, root C.vt_node, abs_path string, check JxaCheck, mut stats Stats) []Finding {
	mut r := c.jxa_rule(rule, root, abs_path) or { return [] }
	return c.jxa_run(mut r, r.f.openings, check, mut stats)
}

// jxa_attributes is a rule without preparation on the attributes.
fn (mut c Checker) jxa_attributes(rule string, root C.vt_node, abs_path string, check JxaCheck, mut stats Stats) []Finding {
	mut r := c.jxa_rule(rule, root, abs_path) or { return [] }
	return c.jxa_run(mut r, r.f.attributes, check, mut stats)
}

fn (c &Checker) jxa_report(mut r JxaRule, node int, message string) {
	r.findings << Finding{
		stmt: c.es_tree_position(r.t, node)
		text: message
	}
}

// jxa_type is the elementType of an opening element; it is evaluated once for all the rules.
fn (mut c Checker) jxa_type(mut r JxaRule, opening int) !JsAny {
	if value := r.f.types[opening] {
		return value
	}
	value := c.jxa_element_type(r.t, opening, r.f.settings)!
	r.f.types[opening] = value
	return value
}

// jxa_tag is the elementType as a text: '' for what is not one, which is no element either.
fn (mut c Checker) jxa_tag(mut r JxaRule, opening int) !string {
	return jau_string(c.jxa_type(mut r, opening)!) or { '' }
}

// jxa_list is an option that is a list of texts, none when it is not there.
fn (r &JxaRule) jxa_list(key string) []string {
	return jau_json_strings(r.options[key] or { return [] })
}

// JxaSettings are the settings `jsx-a11y` that getElementType reads.
struct JxaSettings {
	polymorphic_prop string
	// allow_list are the elements polymorphicPropName is for; all of them when it is not `set`.
	allow_list_set bool
	allow_list     []string
	components     map[string]json2.Any
	// label_attributes are the ones that point to the control of a label (`attributes.for`).
	label_attributes []string = ['htmlFor']
}

fn (c &Checker) jxa_settings() JxaSettings {
	settings := (c.settings['jsx-a11y'] or { return JxaSettings{} }).as_map()
	prop := settings['polymorphicPropName'] or { json2.Any('') }
	list := settings['polymorphicAllowList'] or { json2.Any(json2.null) }
	components := settings['components'] or { json2.Any(json2.null) }
	attributes := settings['attributes'] or { json2.Any(json2.null) }
	mut label_attributes := ['htmlFor']
	if attributes is map[string]json2.Any {
		names_of := attributes['for'] or { json2.Any(json2.null) }
		if names_of is []json2.Any {
			label_attributes = jau_json_strings(names_of)
		}
	}
	return JxaSettings{
		label_attributes: label_attributes
		polymorphic_prop: if prop is string { prop } else { '' }
		allow_list_set:   list is []json2.Any
		allow_list:       jau_json_strings(list)
		components:       if components is map[string]json2.Any {
			components.clone()
		} else {
			map[string]json2.Any{}
		}
	}
}

// jxa_element_type is getElementType: the name of the element, or the one it stands for (the prop
// polymorphicPropName, the setting components). It is a string but for a polymorphic prop with
// another value (`<a as />`).
fn (mut c Checker) jxa_element_type(t &estree.EsTree, opening int, settings &JxaSettings) !JsAny {
	mut typ := js_any_text(jau_element_type(t, opening))
	if settings.polymorphic_prop != '' {
		prop := jau_get_prop(t, jau_attributes(t, opening), settings.polymorphic_prop)
		value := c.jau_literal_prop_value(t, prop)!
		if stv_to_boolean(value)
			&& (!settings.allow_list_set || jau_element_type(t, opening) in settings.allow_list) {
			typ = value
		}
	}
	if settings.components.len > 0 {
		key := stv_to_string(typ) or { return jau_throws() }
		if component := settings.components[stv_units_string(key)] {
			return if component is string { js_any_text(component) } else { js_any_undefined() }
		}
	}
	return typ
}

// jxa_is_presentation_role is isPresentationRole: `role` is the literal `presentation` or `none`.
fn (mut c Checker) jxa_is_presentation_role(t &estree.EsTree, attributes []int) !bool {
	role := c.jau_literal_prop_value(t, jau_get_prop(t, attributes, 'role'))!
	return jau_string(role) or { '' } in ['presentation', 'none']
}

// jxa_is_hidden is isHiddenFromScreenReader: `aria-hidden` is true, or an `<input type="hidden">`.
fn (mut c Checker) jxa_is_hidden(t &estree.EsTree, element_type JsAny, attributes []int) !bool {
	typ := jau_string(element_type) or { return jau_throws() }
	if jau_upper(typ) == 'INPUT' {
		value := c.jau_literal_prop_value(t, jau_get_prop(t, attributes, 'type'))!
		if stv_to_boolean(value) {
			// A TypeError for what is not a string (`<input type />`).
			if jau_upper(jau_string(value) or { return jau_throws() }) == 'HIDDEN' {
				return true
			}
		}
	}
	hidden := c.jau_prop_value(t, jau_get_prop(t, attributes, 'aria-hidden'))!
	return hidden.kind == .boolean_ && hidden.boolean
}

// jxa_has_accessible_child is hasAccessibleChild of a JSXElement.
fn (mut c Checker) jxa_has_accessible_child(t &estree.EsTree, element int, settings &JxaSettings) !bool {
	for child in t.list(element, .children) or { []int{} } {
		accessible := match t.typ(child) {
			.jsx_text {
				(t.string_of(child, .value) or { '' }) != ''
			}
			.jsx_element {
				opening := rh_child(t, child, .opening_element)
				typ := c.jxa_element_type(t, opening, settings)!
				!c.jxa_is_hidden(t, typ, jau_attributes(t, opening))!
			}
			.jsx_expression_container {
				expression := rh_child(t, child, .expression)
				!rh_is(t, expression, .identifier) || rh_name(t, expression) != 'undefined'
			}
			else {
				false
			}
		}
		if accessible {
			return true
		}
	}
	return jau_has_any_prop(t, jau_attributes(t, rh_child(t, element, .opening_element)), [
		'dangerouslySetInnerHTML',
		'children',
	])
}

// jxa_role is the literal value of the attribute `role`.
fn (mut c Checker) jxa_role(t &estree.EsTree, attributes []int) !JsAny {
	return c.jau_literal_prop_value(t, jau_get_prop(t, attributes, 'role'))
}

fn jxa_is_nullish(v JsAny) bool {
	return v.kind in [.undefined_, .null_]
}

// jxa_text is String(value).
fn jxa_text(v JsAny) !string {
	return stv_units_string(stv_to_string(v) or { return jau_throws() })
}

// jxa_first_role is the first one of the roles of a value that aria-query has.
fn jxa_first_role(role JsAny) !string {
	for name in jau_lower(jxa_text(role)!).split(' ') {
		if name in jxt_roles {
			return name
		}
	}
	return ''
}

// jxa_is_interactive_role is isInteractiveRole. The role `toolbar` is not a widget, but it has
// aria-activedescendant.
fn (mut c Checker) jxa_is_interactive_role(t &estree.EsTree, attributes []int) !bool {
	value := c.jxa_role(t, attributes)!
	if jxa_is_nullish(value) {
		return false
	}
	name := jxa_first_role(value)!
	role := jxt_roles[name] or { return false }
	return (!role.abstract && role.widget) || name == 'toolbar'
}

// jxa_is_non_interactive_role is isNonInteractiveRole.
fn (mut c Checker) jxa_is_non_interactive_role(t &estree.EsTree, tag string, attributes []int) !bool {
	if tag !in jxt_dom {
		return false
	}
	role := jxt_roles[jxa_first_role(c.jxa_role(t, attributes)!)!] or { return false }
	return !role.abstract && !role.widget
}

// jxa_is_abstract_role is isAbstractRole.
fn (mut c Checker) jxa_is_abstract_role(t &estree.EsTree, tag string, attributes []int) !bool {
	if tag !in jxt_dom {
		return false
	}
	name := jau_string(c.jxa_role(t, attributes)!) or { return false }
	role := jxt_roles[name] or { return false }
	return role.abstract
}

// jxa_matches: an element has all the attributes of one of the schemas of its name
// (attributesComparator).
fn (mut c Checker) jxa_matches(t &estree.EsTree, schemas map[string][][]JxtAttribute, tag string, attributes []int) !bool {
	for schema in schemas[tag] or { return false } {
		if c.jxa_has_attributes(t, schema, attributes)! {
			return true
		}
	}
	return false
}

fn (mut c Checker) jxa_has_attributes(t &estree.EsTree, schema []JxtAttribute, attributes []int) !bool {
	for wanted in schema {
		mut found := false
		for attribute in attributes {
			if t.typ(attribute) != .jsx_attribute || jau_prop_name(t, attribute) != wanted.name {
				continue
			}
			if wanted.value == ''
				|| jau_is_string(c.jau_literal_prop_value(t, jau_attribute(t, attribute))!, wanted.value) {
				found = true
				break
			}
		}
		if !found {
			return false
		}
	}
	return true
}

// jxa_is_interactive_element is isInteractiveElement.
fn (mut c Checker) jxa_is_interactive_element(t &estree.EsTree, tag string, attributes []int) !bool {
	if tag !in jxt_dom {
		return false
	}
	if c.jxa_matches(t, jxt_interactive_elements, tag, attributes)! {
		return true
	}
	if c.jxa_matches(t, jxt_non_interactive_elements, tag, attributes)! {
		return false
	}
	return c.jxa_matches(t, jxt_interactive_ax_elements, tag, attributes)
}

// jxa_is_non_interactive_element is isNonInteractiveElement: no `header`, which only has a role as a
// child of the body, and no `td`.
fn (mut c Checker) jxa_is_non_interactive_element(t &estree.EsTree, tag string, attributes []int) !bool {
	if tag !in jxt_dom || tag in ['header', 'td'] {
		return false
	}
	if c.jxa_matches(t, jxt_non_generic_elements, tag, attributes)! {
		return true
	}
	if c.jxa_matches(t, jxt_interactive_elements, tag, attributes)! {
		return false
	}
	return c.jxa_matches(t, jxt_non_interactive_ax_elements, tag, attributes)
}

// jxa_explicit_role is getExplicitRole: the role in lower case, '' when aria-query does not have it.
fn (mut c Checker) jxa_explicit_role(t &estree.EsTree, attributes []int) !string {
	role := jau_lower(jau_string(c.jxa_role(t, attributes)!) or { return '' })
	return if role in jxt_roles { role } else { '' }
}

// jxa_messages: the rules build their messages.
const jxa_messages = map[string]string{}

// jxa_implicit_roles are the elements with the same role whatever their attributes.
const jxa_implicit_roles = {
	'article':  'article'
	'aside':    'complementary'
	'body':     'document'
	'button':   'button'
	'datalist': 'listbox'
	'details':  'group'
	'dialog':   'dialog'
	'form':     'form'
	'h1':       'heading'
	'h2':       'heading'
	'h3':       'heading'
	'h4':       'heading'
	'h5':       'heading'
	'h6':       'heading'
	'hr':       'separator'
	'li':       'listitem'
	'meter':    'progressbar'
	'nav':      'navigation'
	'ol':       'list'
	'option':   'option'
	'output':   'status'
	'progress': 'progressbar'
	'section':  'region'
	'select':   'listbox'
	'tbody':    'rowgroup'
	'textarea': 'textbox'
	'tfoot':    'rowgroup'
	'thead':    'rowgroup'
	'ul':       'list'
}

// jxa_implicit_role is getImplicitRole (src/util/implicitRoles), '' for none.
fn (mut c Checker) jxa_implicit_role(t &estree.EsTree, tag string, attributes []int) !string {
	match tag {
		'a', 'area', 'link' {
			return if jau_get_prop(t, attributes, 'href').found { 'link' } else { '' }
		}
		'img' {
			alt := jau_get_prop(t, attributes, 'alt')
			if alt.found && jau_is_string(c.jau_literal_prop_value(t, alt)!, '') {
				return ''
			}
			src := c.jau_literal_prop_value(t, jau_get_prop(t, attributes, 'src'))!
			if !jxa_is_nullish(src) {
				if src.kind == .array_ {
					return if js_elements(src).any(jau_is_string(it, '.svg')) { '' } else { 'img' }
				}
				if (jau_string(src) or { return jau_throws() }).contains('.svg') {
					return ''
				}
			}
			return 'img'
		}
		'input' {
			typ := c.jau_literal_prop_value(t, jau_get_prop(t, attributes, 'type'))!
			return match jau_upper(jau_string(typ) or { '' }) {
				'BUTTON', 'IMAGE', 'RESET', 'SUBMIT' { 'button' }
				'CHECKBOX' { 'checkbox' }
				'RADIO' { 'radio' }
				'RANGE' { 'slider' }
				else { 'textbox' }
			}
		}
		'menuitem' {
			typ := c.jau_literal_prop_value(t, jau_get_prop(t, attributes, 'type'))!
			return match jau_upper(jau_string(typ) or { '' }) {
				'COMMAND' { 'menuitem' }
				'CHECKBOX' { 'menuitemcheckbox' }
				'RADIO' { 'menuitemradio' }
				else { '' }
			}
		}
		'menu' {
			typ := c.jau_literal_prop_value(t, jau_get_prop(t, attributes, 'type'))!
			if !stv_to_boolean(typ) {
				return ''
			}
			text := jau_string(typ) or { return jau_throws() }
			return if jau_upper(text) == 'TOOLBAR' { 'toolbar' } else { '' }
		}
		'__proto__', '__defineGetter__', '__defineSetter__' {
			// What the table of the roles has of Object.prototype, which throws when it is called.
			return jau_throws()
		}
		else {
			return jxa_implicit_roles[tag] or { '' }
		}
	}
}

// jxa_tab_index is getTabIndex: a literal is a whole number or undefined, the rest is its value.
fn (mut c Checker) jxa_tab_index(t &estree.EsTree, attribute JauAttribute) !JsAny {
	literal := c.jau_literal_prop_value(t, attribute)!
	match literal.kind {
		.string_, .number_ {
			if literal.kind == .string_ && js_string_length(literal) == 0 {
				return js_any_undefined()
			}
			value := stv_to_number(literal) or { return jau_throws() }
			if math.is_nan(value) || math.is_inf(value, 0) || math.floor(value) != value {
				return js_any_undefined()
			}
			return js_any_number(value)
		}
		.boolean_ {
			return js_any_undefined()
		}
		else {
			return c.jau_prop_value(t, attribute)
		}
	}
}

// jxa_at_least is `value >= limit`.
fn jxa_at_least(value JsAny, limit int) !bool {
	result := stv_binary_operation('>=', value, js_any_number(limit)) or { return jau_throws() }
	return stv_to_boolean(result)
}

// jxa_is_disabled is isDisabledElement.
fn (mut c Checker) jxa_is_disabled(t &estree.EsTree, attributes []int) !bool {
	disabled := c.jau_prop_value(t, jau_get_prop(t, attributes, 'disabled'))!
	if disabled.kind != .undefined_ {
		return true
	}
	aria := c.jau_literal_prop_value(t, jau_get_prop(t, attributes, 'aria-disabled'))!
	return aria.kind == .boolean_ && aria.boolean
}

// jxa_is_content_editable is isContentEditable: the code of the value is `"true"`.
fn jxa_is_content_editable(t &estree.EsTree, attributes []int) bool {
	prop := jau_get_prop(t, attributes, 'contentEditable')
	return rh_is(t, prop.value, .literal) && t.string_of(prop.value, .raw) or { '' } == '"true"'
}

// jxa_is_non_literal is isNonLiteralProperty.
fn jxa_is_non_literal(t &estree.EsTree, attributes []int, name string) bool {
	prop := jau_get_prop(t, attributes, name)
	if !prop.found || prop.value < 0 || t.typ(prop.value) == .literal {
		return false
	}
	expression := if prop.from_spread { prop.value } else { rh_child(t, prop.value, .expression) }
	return !rh_is(t, expression, .identifier) || rh_name(t, expression) != 'undefined'
}

// jxa_has_handler: an attribute of those names has a value that is not null or undefined.
fn (mut c Checker) jxa_has_handler(t &estree.EsTree, attributes []int, handlers []string) !bool {
	for name in handlers {
		if jau_has_prop(t, attributes, name)
			&& !jxa_is_nullish(c.jau_prop_value(t, jau_get_prop(t, attributes, name))!) {
			return true
		}
	}
	return false
}

// The eventHandlersByType of jsx-ast-utils that the rules use.
const jxa_focus_handlers = ['onFocus', 'onBlur']
const jxa_image_handlers = ['onLoad', 'onError']
const jxa_keyboard_handlers = ['onKeyDown', 'onKeyPress', 'onKeyUp']
const jxa_mouse_handlers = ['onClick', 'onContextMenu', 'onDblClick', 'onDoubleClick', 'onDrag',
	'onDragEnd', 'onDragEnter', 'onDragExit', 'onDragLeave', 'onDragOver', 'onDragStart', 'onDrop',
	'onMouseDown', 'onMouseEnter', 'onMouseLeave', 'onMouseMove', 'onMouseOut', 'onMouseOver',
	'onMouseUp']

// jxa_may_contain is mayContainChildComponent: an element under the node, at most `max_depth` levels
// below it, has a name of the pattern. An expression may give one.
fn (mut c Checker) jxa_may_contain(mut r JxaRule, node int, glob ReaGlob, max_depth int, depth int) !bool {
	if depth > max_depth {
		return false
	}
	t := r.t
	for child in t.list(node, .children) or { []int{} } {
		typ := t.typ(child)
		if typ == .jsx_expression_container {
			return true
		}
		if typ == .jsx_element && !glob.comment {
			name := c.jxa_type(mut r, rh_child(t, child, .opening_element))!
			if glob.matches(jau_string(name) or { return jau_throws() }) {
				return true
			}
		}
		if c.jxa_may_contain(mut r, child, glob, max_depth, depth + 1)! {
			return true
		}
	}
	return false
}

// jxa_trimmed is tryTrim(value), as a condition.
fn jxa_trimmed(value JsAny) bool {
	return if text := jau_string(value) { js_trim(text) != '' } else { stv_to_boolean(value) }
}

// jxa_has_labelling_prop is hasLabellingProp. A spread attribute may have one.
fn (mut c Checker) jxa_has_labelling_prop(t &estree.EsTree, opening int, labels []string) !bool {
	for attribute in jau_attributes(t, opening) {
		if t.typ(attribute) != .jsx_attribute {
			return true
		}
		name := jau_prop_name(t, attribute)
		if (name in ['alt', 'aria-label', 'aria-labelledby'] || name in labels)
			&& jxa_trimmed(c.jau_prop_value(t, jau_attribute(t, attribute))!) {
			return true
		}
	}
	return false
}

// jxa_may_have_label is mayHaveAccessibleLabel: the node or one under it, at most `max_depth`
// levels below it, gives a text. `r.globs` are the components that are controls.
fn (mut c Checker) jxa_may_have_label(mut r JxaRule, node int, labels []string, max_depth int, depth int) !bool {
	if depth > max_depth {
		return false
	}
	t := r.t
	typ := t.typ(node)
	if typ == .jsx_expression_container {
		return true
	}
	if typ == .jsx_text && js_trim(t.string_of(node, .value) or { '' }) != '' {
		return true
	}
	children := t.list(node, .children) or { []int{} }
	if typ == .jsx_element {
		opening := rh_child(t, node, .opening_element)
		if c.jxa_has_labelling_prop(t, opening, labels)! {
			return true
		}
		if children.len == 0 {
			value := c.jxa_type(mut r, opening)!
			if value.kind == .undefined_ {
				return jau_throws()
			}
			name := jau_string(value) or { '' }
			if name != '' && !rea_starts_lower(name) && !r.globs.any(it.matches(name)) {
				return true
			}
		}
	}
	for child in children {
		if c.jxa_may_have_label(mut r, child, labels, max_depth, depth + 1)! {
			return true
		}
	}
	return false
}

// jxa_depth is the option `depth`: 2 by default and 25 at most.
fn (r &JxaRule) jxa_depth() int {
	value := r.options['depth'] or { return 2 }
	return int(math.min(value.f64(), 25))
}

// jxa_has_label_id is validateID: the first one of the attributes for the control of a label that
// the element has has a value.
fn (mut c Checker) jxa_has_label_id(r &JxaRule, opening int) !bool {
	attributes := jau_attributes(r.t, opening)
	for name in r.f.settings.label_attributes {
		if jau_has_prop(r.t, attributes, name) {
			return stv_to_boolean(c.jau_prop_value(r.t, jau_get_prop(r.t, attributes, name))!)
		}
	}
	return false
}

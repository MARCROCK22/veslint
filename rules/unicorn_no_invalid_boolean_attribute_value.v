module rules

import jsregexp
import time
import tsgo { TypeResponse }

// Port of the `unicorn/no-invalid-boolean-attribute-value` rule of eslint-plugin-unicorn 81.0.2 (it
// has no options), with its suggestions.

const udba_messages = {
	'no-invalid-boolean-attribute-value':        'Invalid value for boolean attribute `{{attribute}}`. Use an empty string or the attribute name; remove the attribute to represent false.'
	'no-invalid-boolean-attribute-value/remove': 'Remove the `{{attribute}}` attribute.'
	'no-invalid-boolean-attribute-value/empty':  'Set the `{{attribute}}` attribute to an empty string.'
}

// Native HTML tags and interfaces: htmlElementTagsByType.
const udba_tags_by_type = {
	'HTMLAnchorElement':          'a'
	'HTMLElement':                'abbr address article aside b bdi bdo cite code dd dfn dt em figcaption figure footer header hgroup i kbd main mark nav noscript rp rt ruby s samp search section small strong sub summary sup u var wbr'
	'HTMLAreaElement':            'area'
	'HTMLAudioElement':           'audio'
	'HTMLBaseElement':            'base'
	'HTMLQuoteElement':           'blockquote q'
	'HTMLBodyElement':            'body'
	'HTMLBRElement':              'br'
	'HTMLButtonElement':          'button'
	'HTMLCanvasElement':          'canvas'
	'HTMLTableCaptionElement':    'caption'
	'HTMLTableColElement':        'col colgroup'
	'HTMLDataElement':            'data'
	'HTMLDataListElement':        'datalist'
	'HTMLModElement':             'del ins'
	'HTMLDetailsElement':         'details'
	'HTMLDialogElement':          'dialog'
	'HTMLDivElement':             'div'
	'HTMLDListElement':           'dl'
	'HTMLEmbedElement':           'embed'
	'HTMLFieldSetElement':        'fieldset'
	'HTMLFormElement':            'form'
	'HTMLHeadingElement':         'h1 h2 h3 h4 h5 h6'
	'HTMLHeadElement':            'head'
	'HTMLHRElement':              'hr'
	'HTMLHtmlElement':            'html'
	'HTMLIFrameElement':          'iframe'
	'HTMLImageElement':           'img'
	'HTMLInputElement':           'input'
	'HTMLLabelElement':           'label'
	'HTMLLegendElement':          'legend'
	'HTMLLIElement':              'li'
	'HTMLLinkElement':            'link'
	'HTMLMapElement':             'map'
	'HTMLMenuElement':            'menu'
	'HTMLMetaElement':            'meta'
	'HTMLMeterElement':           'meter'
	'HTMLObjectElement':          'object'
	'HTMLOListElement':           'ol'
	'HTMLOptGroupElement':        'optgroup'
	'HTMLOptionElement':          'option'
	'HTMLOutputElement':          'output'
	'HTMLParagraphElement':       'p'
	'HTMLPictureElement':         'picture'
	'HTMLPreElement':             'pre'
	'HTMLProgressElement':        'progress'
	'HTMLScriptElement':          'script'
	'HTMLSelectElement':          'select'
	'HTMLSelectedContentElement': 'selectedcontent'
	'HTMLSlotElement':            'slot'
	'HTMLSourceElement':          'source'
	'HTMLSpanElement':            'span'
	'HTMLStyleElement':           'style'
	'HTMLTableElement':           'table'
	'HTMLTableSectionElement':    'tbody tfoot thead'
	'HTMLTableCellElement':       'td th'
	'HTMLTemplateElement':        'template'
	'HTMLTextAreaElement':        'textarea'
	'HTMLTimeElement':            'time'
	'HTMLTitleElement':           'title'
	'HTMLTableRowElement':        'tr'
	'HTMLTrackElement':           'track'
	'HTMLUListElement':           'ul'
	'HTMLVideoElement':           'video'
}

const udba_global_attributes = ['autofocus', 'headingreset', 'inert', 'itemscope']

// booleanAttributeTypes: the elements that have the attribute.
const udba_attribute_types = {
	'allowfullscreen':                 ['HTMLIFrameElement']
	'alpha':                           ['HTMLInputElement']
	'async':                           ['HTMLScriptElement']
	'autoplay':                        ['HTMLAudioElement', 'HTMLVideoElement']
	'checked':                         ['HTMLInputElement']
	'controls':                        ['HTMLAudioElement', 'HTMLVideoElement', 'HTMLImageElement']
	'default':                         ['HTMLTrackElement']
	'defer':                           ['HTMLScriptElement']
	'disabled':                        ['HTMLButtonElement', 'HTMLInputElement', 'HTMLOptGroupElement',
		'HTMLOptionElement', 'HTMLSelectElement', 'HTMLTextAreaElement', 'HTMLFieldSetElement',
		'HTMLLinkElement']
	'formnovalidate':                  ['HTMLButtonElement', 'HTMLInputElement']
	'ismap':                           ['HTMLImageElement']
	'loop':                            ['HTMLAudioElement', 'HTMLVideoElement']
	'multiple':                        ['HTMLInputElement', 'HTMLSelectElement']
	'muted':                           ['HTMLAudioElement', 'HTMLVideoElement']
	'nomodule':                        ['HTMLScriptElement']
	'novalidate':                      ['HTMLFormElement']
	'open':                            ['HTMLDetailsElement', 'HTMLDialogElement']
	'playsinline':                     ['HTMLVideoElement']
	'readonly':                        ['HTMLInputElement', 'HTMLTextAreaElement']
	'required':                        ['HTMLInputElement', 'HTMLSelectElement', 'HTMLTextAreaElement']
	'reversed':                        ['HTMLOListElement']
	'selected':                        ['HTMLOptionElement']
	'shadowrootclonable':              ['HTMLTemplateElement']
	'shadowrootcustomelementregistry': ['HTMLTemplateElement']
	'shadowrootdelegatesfocus':        ['HTMLTemplateElement']
	'shadowrootserializable':          ['HTMLTemplateElement']
}

fn (mut c Checker) lint_unicorn_no_invalid_boolean_attribute_value(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if !un_is_call(t, node, arguments_length: 2)
			|| !un_is_member(t, t.node(node, .callee) or { -1 }) {
			continue
		}
		stats.checked++
		findings << c.udba_problem(mut ctx, node) or { continue }
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// udba_lower ports toAsciiLowerCase.
fn udba_lower(s string) string {
	return s.bytes().map(if it >= `A` && it <= `Z` { it + 32 } else { it }).bytestr()
}

// udba_static_string ports getStaticString.
fn (mut c Checker) udba_static_string(ctx &UnCtx, node int) ?string {
	result := c.unb_static_value_for_control_flow(ctx.root, ctx.t, node)?
	return if result.value.kind == .string_ { js_any_string_value(result.value)? } else { none }
}

// udba_member_name ports getMemberName.
fn (mut c Checker) udba_member_name(ctx &UnCtx, node int) ?string {
	property := ctx.t.node(node, .property)?
	if ctx.t.flag(node, .computed) or { false } {
		return c.udba_static_string(ctx, property)
	}
	return if ctx.t.typ(property) == .identifier { ctx.t.string_of(property, .name)? } else { none }
}

fn (mut c Checker) udba_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	callee := t.node(node, .callee)?
	arguments := t.list(node, .arguments)?
	value_node := arguments[1]
	if c.udba_member_name(&ctx, callee)? != 'setAttribute' {
		return none
	}
	attribute := udba_lower(c.udba_static_string(&ctx, arguments[0])?)
	is_global := attribute in udba_global_attributes
	if !is_global && attribute !in udba_attribute_types {
		return none
	}
	result := c.unb_static_value_for_control_flow(ctx.root, t, value_node)?
	if result.value.kind !in [.undefined_, .null_, .boolean_, .number_, .string_, .bigint_] {
		return none
	}
	value := udba_lower(js_any_string_value(result.value)?)
	if value == '' || value == attribute {
		return none
	}
	mut visited := map[int]bool{}
	types := c.udba_receiver_types(mut ctx, t.node(callee, .object)?, mut visited)?
	if types.len == 0 {
		return none
	}
	if !is_global {
		allowed := udba_attribute_types[attribute] or { return none }
		if types.any(it !in allowed) {
			return none
		}
	}
	data := {
		'attribute': attribute
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, value_node)
		message_id: 'no-invalid-boolean-attribute-value'
		data:       data
	}
	if value != 'false' {
		if c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, value_node), [], false) {
			return finding
		}
		return Finding{
			...finding
			suggestions: [
				Suggestion{
					message_id: 'no-invalid-boolean-attribute-value/empty'
					data:       data
					fix:        fix_replace_range(t.nodes[value_node].start, t.nodes[value_node].end, "''")
				},
			]
		}
	}
	property := t.node(callee, .property)?
	removed := c.unb_argument_removal_range(t, ctx.tokens, value_node) or { return finding }
	if c.unb_would_remove_comments(ctx.tokens, UnbRange{removed.start, t.nodes[node].end - 1}, [], false)
		|| c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, property), [], false) {
		return finding
	}
	name := if t.flag(callee, .computed) or { false } {
		"'removeAttribute'"
	} else {
		'removeAttribute'
	}
	has_fix, fix := c.merge_fixes([
		fix_replace_range(t.nodes[property].start, t.nodes[property].end, name),
		c.unb_remove_argument(t, ctx.tokens, value_node) or { return finding },
	]) or { return finding }
	if !has_fix {
		return finding
	}
	return Finding{
		...finding
		suggestions: [
			Suggestion{
				message_id: 'no-invalid-boolean-attribute-value/remove'
				data:       data
				fix:        fix
			},
		]
	}
}

// udba_is_document ports isDocument.
fn (mut c Checker) udba_is_document(ctx &UnCtx, node int, mut visited map[int]bool) bool {
	t := ctx.t
	if t.typ(node) == .identifier {
		if t.string_of(node, .name) or { '' } == 'document'
			&& c.unb_is_global_identifier(ctx.root, t, node) {
			return true
		}
		v := c.un_find_variable(ctx, node)
		def := c.unb_single_definition(ctx.root, v) or { return false }
		initializer := c.unb_definition_initializer_of(t, def, 'const') or { return false }
		if visited[v] {
			return false
		}
		visited[v] = true
		return c.udba_is_document(ctx, initializer, mut visited)
	}
	if !un_is_member(t, node, optional: false)
		|| c.udba_member_name(ctx, node) or { '' } != 'document' {
		return false
	}
	object := t.node(node, .object) or { return false }
	return t.typ(object) == .identifier
		&& t.string_of(object, .name) or { '' } in ['globalThis', 'self', 'window']
		&& c.unb_is_global_identifier(ctx.root, t, object)
}

// udba_merge joins the sets of types of the members of a union.
fn udba_merge(mut types []string, more []string) {
	for name in more {
		if name !in types {
			types << name
		}
	}
}

// udba_is_native: nativeElementTypes.has(name).
fn udba_is_native(name string) bool {
	return name != 'HTMLElement' && name in udba_tags_by_type
}

// udba_annotation_types ports getTypesFromAnnotation: none for an annotation that says nothing, []
// for null and undefined.
fn (mut c Checker) udba_annotation_types(ctx &UnCtx, node int, mut visited map[int]bool) ?[]string {
	t := ctx.t
	if node < 0 {
		return none
	}
	match t.typ(node) {
		.ts_type_annotation {
			return c.udba_annotation_types(ctx, t.node(node, .type_annotation)?, mut visited)
		}
		.ts_null_keyword, .ts_undefined_keyword {
			return []string{}
		}
		.ts_union_type {
			mut types := []string{}
			for member in t.list(node, .types)? {
				udba_merge(mut types, c.udba_annotation_types(ctx, member, mut visited)?)
			}
			return types
		}
		.ts_type_reference {
			name_node := t.node(node, .type_name)?
			if t.typ(name_node) != .identifier {
				return none
			}
			v := c.un_find_variable(ctx, name_node)
			if v < 0 || c.scope_tree(ctx.root).variables[v].defs.len == 0 {
				name := t.string_of(name_node, .name)?
				return if udba_is_native(name) { [name] } else { none }
			}
			def := c.unb_single_definition(ctx.root, v)?
			alias := c.es_index_of(t, def.node)?
			if !c.un_is_type_alias(t, alias) || visited[v] {
				return none
			}
			visited[v] = true
			types := c.udba_annotation_types(ctx, t.node(alias, .type_annotation)?, mut visited)
			visited.delete(v)
			return types
		}
		else {
			return none
		}
	}
}

// udba_native_types ports getNativeTypes: whether the type is one of native elements (or nullish), and
// which ones.
fn (mut c Checker) udba_native_types(typ TypeResponse) !(bool, []string) {
	if unc_is_unknown_type(typ) {
		return false, []string{}
	}
	if unc_is_nullish_type(typ) {
		return true, []string{}
	}
	if typ.flags & type_flag_union != 0 {
		mut types := []string{}
		for member in c.members_of(typ)! {
			known, more := c.udba_native_types(member)!
			if !known {
				return false, []string{}
			}
			udba_merge(mut types, more)
		}
		return true, types
	}
	symbol := c.unb_type_symbol(typ)!
	if !udba_is_native(symbol.name) || !c.unc_is_default_library_symbol(symbol)! {
		return false, []string{}
	}
	return true, [symbol.name]
}

// udba_checker_types ports getTypesFromTypeInformation.
fn (mut c Checker) udba_checker_types(ctx &UnCtx, node int) ?[]string {
	typ := c.un_ts_type(ctx, node)?
	known, types := c.udba_native_types(typ) or { return none }
	return if known { types } else { none }
}

// udba_receiver_types ports getReceiverTypes: the native elements the value may be, none if unknown.
fn (mut c Checker) udba_receiver_types(mut ctx UnCtx, node int, mut visited map[int]bool) ?[]string {
	t := ctx.t
	mut aliases := map[int]bool{}
	if t.typ(node) in [.chain_expression, .ts_non_null_expression, .ts_satisfies_expression] {
		return c.udba_receiver_types(mut ctx, t.node(node, .expression)?, mut visited)
	}
	if unb_is_type_assertion(t, node) {
		if types := c.udba_annotation_types(&ctx, t.node(node, .type_annotation)?, mut aliases) {
			return types
		}
		return c.udba_checker_types(&ctx, node)
	}
	if t.typ(node) == .identifier {
		v := c.un_find_variable(&ctx, node)
		if v >= 0 && visited[v] {
			return none
		}
		if def := c.unb_single_definition(ctx.root, v) {
			if initializer := c.unb_definition_initializer_of(t, def, '') {
				visited[v] = true
				types := c.udba_receiver_types(mut ctx, initializer, mut visited)
				visited.delete(v)
				// The origin excludes a mutable binding, but only its type identifies it.
				if known := types {
					if def.parent_kind == 'const' || known.len == 0 {
						return known
					}
				}
			}
			if name := c.es_index_of(t, def.name) {
				if types := c.udba_annotation_types(&ctx, t.node(name, .type_annotation) or { -1 }, mut
					aliases)
				{
					return types
				}
			}
		}
		return c.udba_checker_types(&ctx, node)
	}
	callee := if un_is_call(t, node) { t.node(node, .callee)? } else { -1 }
	if !un_is_member(t, callee) {
		return c.udba_checker_types(&ctx, node)
	}
	method := c.udba_member_name(&ctx, callee) or { '' }
	if method !in ['createElement', 'createElementNS', 'querySelector'] {
		return c.udba_checker_types(&ctx, node)
	}
	// An empty set prevents inferred query and creation types from bypassing these exclusions.
	mut documents := map[int]bool{}
	if !c.udba_is_document(&ctx, t.node(callee, .object)?, mut documents) {
		return []string{}
	}
	tag := c.udba_created_tag(&ctx, method, t.list(node, .arguments)?) or { return []string{} }
	for typ, tags in udba_tags_by_type {
		if tag in tags.split(' ') {
			return [typ]
		}
	}
	return []string{}
}

// udba_created_tag is the tag of the element that a method of `document` creates or finds.
fn (mut c Checker) udba_created_tag(ctx &UnCtx, method string, arguments []int) ?string {
	if method == 'createElementNS' {
		if arguments.len != 2
			|| c.udba_static_string(ctx, arguments[0])? != 'http://www.w3.org/1999/xhtml' {
			return none
		}
		return c.udba_static_string(ctx, arguments[1])
	}
	if arguments.len != 1 {
		return none
	}
	value := c.udba_static_string(ctx, arguments[0])?
	if method == 'createElement' {
		return udba_lower(value)
	}
	tag := udba_lower(udba_selector_tag(value)?)
	return if tag in ['a', 'script', 'style', 'title'] { none } else { tag }
}

// ---- getSelectorTag, with what @eslint/css-tree 4.1.1 reads as a selector list

fn udba_is_css_space(ch rune) bool {
	return ch in [`\n`, `\r`, `\f`, `\t`, ` `]
}

fn udba_is_hex(ch rune) bool {
	return (ch >= `0` && ch <= `9`) || (ch >= `a` && ch <= `f`) || (ch >= `A` && ch <= `F`)
}

fn udba_is_name_start(ch rune) bool {
	return (ch >= `a` && ch <= `z`) || (ch >= `A` && ch <= `Z`) || ch >= 0x80 || ch == `_`
}

fn udba_char(text []rune, i int) rune {
	return if i < text.len { text[i] } else { rune(0) }
}

// udba_is_escape ports isValidEscape for what is at `i`.
fn udba_is_escape(text []rune, i int) bool {
	next := udba_char(text, i + 1)
	return udba_char(text, i) == `\\` && next !in [rune(0), `\n`, `\r`, `\f`]
}

// udba_is_ident_start ports isIdentifierStart, without a `-->`.
fn udba_is_ident_start(text []rune, i int) bool {
	first := udba_char(text, i)
	if first == `-` {
		next := udba_char(text, i + 1)
		return udba_is_name_start(next) || (next == `-` && udba_char(text, i + 2) != `>`)
			|| udba_is_escape(text, i + 1)
	}
	return udba_is_name_start(first) || udba_is_escape(text, i)
}

// udba_escape_end ports consumeEscaped.
fn udba_escape_end(text []rune, start int) int {
	mut i := start + 2
	if udba_is_hex(udba_char(text, i - 1)) {
		limit := i + 5
		for i < limit && udba_is_hex(udba_char(text, i)) {
			i++
		}
		if udba_is_css_space(udba_char(text, i)) {
			i += if text[i] == `\r` && udba_char(text, i + 1) == `\n` { 2 } else { 1 }
		}
	}
	return i
}

// udba_name ports consumeName: the end of the name at `start` and its text, decoded.
fn udba_name(text []rune, start int) (int, string) {
	mut i := start
	mut out := []rune{}
	for i < text.len {
		ch := text[i]
		if udba_is_name_start(ch) || (ch >= `0` && ch <= `9`) || ch == `-` {
			out << ch
			i++
			continue
		}
		if !udba_is_escape(text, i) {
			break
		}
		end := udba_escape_end(text, i)
		if udba_is_hex(text[i + 1]) {
			mut code := 0
			for digit in text[i + 1..end] {
				if udba_is_hex(digit) {
					value := if digit <= `9` { digit - `0` } else { (digit | 0x20) - `a` + 10 }
					code = code * 16 + int(value)
				}
			}
			is_invalid := code == 0 || code > 0x10ffff || (code >= 0xd800 && code <= 0xdfff)
			out << if is_invalid { rune(0xfffd) } else { rune(code) }
		} else {
			out << text[i + 1]
		}
		i = end
	}
	return i, jsregexp.string_of_runes(out)
}

// udba_skip_comments is the offset after the comments at `start`.
fn udba_skip_comments(text []rune, start int) int {
	mut i := start
	for udba_char(text, i) == `/` && udba_char(text, i + 1) == `*` {
		i += 2
		for i < text.len && !(text[i] == `*` && udba_char(text, i + 1) == `/`) {
			i++
		}
		i = if i < text.len { i + 2 } else { i }
	}
	return i
}

// udba_selector_tag is the tag of a selector with only a type and then classes and ids, in a list of
// its own; none for any other selector and for what css-tree does not parse.
fn udba_selector_tag(selector string) ?string {
	text := jsregexp.runes_of_string(selector)
	mut i := if udba_char(text, 0) in [rune(0xfeff), rune(0xfffe)] { 1 } else { 0 }
	for {
		next := udba_skip_comments(text, i)
		if udba_is_css_space(udba_char(text, next)) {
			i = next + 1
			continue
		}
		i = next
		break
	}
	if !udba_is_ident_start(text, i) {
		return none
	}
	end, tag := udba_name(text, i)
	i = end
	for {
		mut has_space := false
		for {
			next := udba_skip_comments(text, i)
			if !udba_is_css_space(udba_char(text, next)) {
				i = next
				break
			}
			has_space = true
			i = next + 1
		}
		if i >= text.len {
			return tag
		}
		if text[i] == `,` {
			// A comma at the very end starts no other selector.
			return if i + 1 == text.len { tag } else { none }
		}
		// A combinator.
		if has_space {
			return none
		}
		if text[i] == `.` && udba_is_ident_start(text, i + 1) {
			i, _ = udba_name(text, i + 1)
			continue
		}
		next := udba_char(text, i + 1)
		if text[i] == `#` && (udba_is_name_start(next) || (next >= `0` && next <= `9`) || next == `-`
			|| udba_is_escape(text, i + 1)) {
			i, _ = udba_name(text, i + 1)
			continue
		}
		return none
	}
	return none
}

module rules

// Port of the `jsx-a11y/media-has-caption` rule of eslint-plugin-jsx-a11y 6.10.2: `<audio>` and
// `<video>` have a `<track>` with captions.

const jmhc_message = 'Media elements such as <audio> and <video> must have a <track> for captions.'

fn jmhc_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	typ := c.jxa_type(mut r, node)!
	tag := jau_string(typ) or {
		// An option that is not there is undefined in the list of the elements.
		if typ.kind != .undefined_ || ('audio' in r.options && 'video' in r.options) {
			return
		}
		''
	}
	if typ.kind == .string_ && tag !in ['audio', 'video'] && tag !in r.jxa_list('audio')
		&& tag !in r.jxa_list('video') {
		return
	}
	muted := c.jau_literal_prop_value(t, jau_get_prop(t, jau_attributes(t, node), 'muted'))!
	if muted.kind == .boolean_ && muted.boolean {
		return
	}
	mut tracks := []int{}
	for child in t.list(t.nodes[node].parent, .children) or { []int{} } {
		if t.typ(child) != .jsx_element {
			continue
		}
		opening := rh_child(t, child, .opening_element)
		name := c.jxa_tag(mut r, opening)!
		if name == 'track' || name in r.jxa_list('track') {
			tracks << opening
		}
	}
	for track in tracks {
		kind := c.jau_literal_prop_value(t, jau_get_prop(t, jau_attributes(t, track), 'kind'))!
		if stv_to_boolean(kind)
			&& jau_lower(jau_string(kind) or { return jau_throws() }) == 'captions' {
			return
		}
	}
	c.jxa_report(mut r, node, jmhc_message)
}

fn (mut c Checker) lint_jsx_a11y_media_has_caption(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_media_has_caption, root, abs_path, jmhc_check, mut stats)
}

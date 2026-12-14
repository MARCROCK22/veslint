module rules

// Port of the `jsx-a11y/mouse-events-have-key-events` rule of eslint-plugin-jsx-a11y 6.10.2: what has
// an event of the mouse that goes in or out has the one of the focus too.

// jmev_pair reports the first one of the handlers that has a value when `key` has none.
fn (mut c Checker) jmev_pair(mut r JxaRule, attributes []int, handlers []string, key string) ! {
	for handler in handlers {
		prop := jau_get_prop(r.t, attributes, handler)
		if jxa_is_nullish(c.jau_prop_value(r.t, prop)!) {
			continue
		}
		if jxa_is_nullish(c.jau_prop_value(r.t, jau_get_prop(r.t, attributes, key))!) {
			c.jxa_report(mut r, prop.node, '${handler} must be accompanied by ${key} for accessibility.')
		}
		return
	}
}

fn jmev_check(mut c Checker, mut r JxaRule, node int) ! {
	name := rh_child(r.t, node, .name)
	if !rh_is(r.t, name, .jsx_identifier) || rh_name(r.t, name) !in jxt_dom {
		return
	}
	attributes := jau_attributes(r.t, node)
	over := if 'hoverInHandlers' in r.options {
		r.jxa_list('hoverInHandlers')
	} else {
		['onMouseOver']
	}
	out := if 'hoverOutHandlers' in r.options {
		r.jxa_list('hoverOutHandlers')
	} else {
		['onMouseOut']
	}
	c.jmev_pair(mut r, attributes, over, 'onFocus')!
	c.jmev_pair(mut r, attributes, out, 'onBlur')!
}

fn (mut c Checker) lint_jsx_a11y_mouse_events_have_key_events(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_mouse_events_have_key_events, root, abs_path, jmev_check, mut stats)
}

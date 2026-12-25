module rules

import estree
import time

// Port of the `unicorn/no-invalid-fetch-options` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options).

const unifo_messages = {
	'no-invalid-fetch-options': '"body" is not allowed when method is "{{method}}".'
}

fn (mut c Checker) lint_unicorn_no_invalid_fetch_options(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		is_target := match t.typ(node) {
			.call_expression {
				un_is_call(t, node, names: ['fetch'], minimum_arguments: 2, optional: false)
			}
			.new_expression {
				un_is_new(t, node, names: ['Request'], minimum_arguments: 2)
			}
			else {
				false
			}
		}
		if !is_target {
			continue
		}
		stats.checked++
		if f := c.unifo_problem(mut ctx, node) {
			findings << f
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unifo_property_name ports getPropertyName (eslint-utils) of a property without a scope:
// `'method'`, `['method']` and `` [`method`] `` are the same name; none when it is not known.
fn (mut c Checker) unifo_property_name(t &estree.EsTree, property int) ?string {
	key := t.node(property, .key)?
	if t.flag(property, .computed) or { false } {
		return c.un_string_if_constant(t, key)
	}
	if t.typ(key) == .literal {
		return es_tree_static_string_value(t, key)
	}
	if t.typ(key) == .private_identifier {
		return none
	}
	return t.string_of(key, .name)
}

// UnifoOption is what getOption gives: whether the option is known, and its property, -1 when it
// is absent.
struct UnifoOption {
	known    bool
	property int = -1
}

// unifo_option ports getOption: the last own property of the options with the name.
fn (mut c Checker) unifo_option(t &estree.EsTree, options int, name string) UnifoOption {
	if options < 0 {
		return UnifoOption{
			known: true
		}
	}
	node := un_unwrap_ts_expression(t, options)
	if t.typ(node) != .object_expression {
		return UnifoOption{}
	}
	properties := t.list(node, .properties) or { []int{} }
	for i := properties.len - 1; i >= 0; i-- {
		property := properties[i]
		// A spread or a computed key with an unknown name can replace an earlier option.
		if t.typ(property) != .property {
			return UnifoOption{}
		}
		property_name := c.unifo_property_name(t, property) or {
			if t.flag(property, .computed) or { false } {
				return UnifoOption{}
			}
			continue
		}
		if property_name == name {
			// What a getter or a setter gives is not known.
			return if (t.string_of(property, .kind) or { '' }) == 'init' {
				UnifoOption{true, property}
			} else {
				UnifoOption{}
			}
		}
	}
	// An explicit prototype can supply an inherited option when there is no own property.
	for property in properties {
		if c.unc_is_prototype_setter_property(t, property) {
			return UnifoOption{}
		}
	}
	return UnifoOption{
		known: true
	}
}

// unifo_method_value ports getMethodValue: `undefined` when the options have no method, none when
// it is not known.
fn (mut c Checker) unifo_method_value(mut ctx UnCtx, options int) ?JsAny {
	option := c.unifo_option(ctx.t, options, 'method')
	if !option.known {
		return none
	}
	if option.property < 0 {
		return JsAny{
			kind: .undefined_
		}
	}
	result := c.un_static_value_for_control_flow(mut ctx, ctx.t.node(option.property, .value)?)?
	return result.value
}

// unifo_body_property ports getBodyProperty: the `body` of the options, -1 for none or a nullish one.
fn (mut c Checker) unifo_body_property(mut ctx UnCtx, options int, must_be_known bool) int {
	t := ctx.t
	property := c.unifo_option(t, options, 'body').property
	if property < 0 {
		return -1
	}
	value := t.node(property, .value) or { return -1 }
	value_node := un_unwrap_ts_expression(t, value)
	// `void …` always evaluates to `undefined`: the body is effectively absent.
	if t.typ(value_node) == .unary_expression
		&& (t.string_of(value_node, .operator) or { '' }) == 'void' {
		return -1
	}
	if result := c.un_static_value_for_control_flow(mut ctx, value_node) {
		return if result.value.kind in [.null_, .undefined_] { -1 } else { property }
	}
	return if !must_be_known || c.un_is_string(mut ctx, value)
		|| t.typ(value_node) == .new_expression {
		property
	} else {
		-1
	}
}

// UnifoInput is what getInputChain gives: the `new Request(…)` the input goes through, the input of
// the last one, and that input or the initializer of its variable.
struct UnifoInput {
	requests    []int
	input       int
	initializer int
}

// unifo_input_chain ports getInputChain.
fn (mut c Checker) unifo_input_chain(ctx &UnCtx, from int) UnifoInput {
	t := ctx.t
	mut input := from
	mut requests := []int{}
	for {
		node := un_unwrap_ts_expression(t, input)
		initializer := un_unwrap_ts_expression(t, c.un_const_initializer(ctx.root, t, node) or {
			node
		})
		if !un_is_new(t, initializer, names: ['Request'], minimum_arguments: 1)
			|| initializer in requests {
			return UnifoInput{requests, input, initializer}
		}
		argument := (t.list(initializer, .arguments) or { []int{} })[0]
		if t.typ(argument) == .spread_element {
			return UnifoInput{requests, input, initializer}
		}
		requests << initializer
		input = argument
	}
	return UnifoInput{requests, input, input}
}

// unifo_request_options are the options of a `new Request(…)`, -1 for none.
fn unifo_request_options(t &estree.EsTree, request int) int {
	arguments := t.list(request, .arguments) or { return -1 }
	return if arguments.len > 1 { arguments[1] } else { -1 }
}

// unifo_input_method ports getInputMethod: the method of a Request, or `GET` for a URL.
fn (mut c Checker) unifo_input_method(mut ctx UnCtx, chain UnifoInput) ?JsAny {
	for request in chain.requests {
		// A Request input supplies its own method when the options omit it.
		method := c.unifo_method_value(mut ctx, unifo_request_options(ctx.t, request))?
		if method.kind != .undefined_ {
			return method
		}
	}
	// An unknown input can be a Request with a different method.
	if un_is_new(ctx.t, chain.initializer, names: ['URL']) || c.un_is_string(mut ctx, chain.input)
		|| c.un_is_string(mut ctx, chain.initializer) {
		return JsAny{
			kind:  .string_
			units: 'GET'.bytes().map(u16(it))
		}
	}
	return none
}

// unifo_problem ports getFetchOptionsProblem for a call of `fetch` or `new Request(…)`.
fn (mut c Checker) unifo_problem(mut ctx UnCtx, call int) ?Finding {
	t := ctx.t
	arguments := t.list(call, .arguments)?
	if t.typ(arguments[0]) == .spread_element {
		return none
	}
	// `as`, `satisfies` and `!` are erased at compile time: the object literal is what runs.
	node := un_unwrap_ts_expression(t, arguments[1])
	if t.typ(node) != .object_expression {
		return none
	}
	explicit_method := c.unifo_method_value(mut ctx, node)?
	chain := c.unifo_input_chain(ctx, arguments[0])
	value := if explicit_method.kind == .undefined_ {
		c.unifo_input_method(mut ctx, chain)?
	} else {
		explicit_method
	}
	if value.kind != .string_ {
		return none
	}
	method := stv_units_string(value.units).to_upper()
	if method !in ['GET', 'HEAD'] {
		return none
	}
	body := c.unifo_body_property(mut ctx, node, false)
	mut reported := node
	if body >= 0 {
		reported = t.node(body, .key)?
	} else {
		// An absent or null body option does not clear a Request's body.
		mut has_body := false
		for request in chain.requests {
			if c.unifo_body_property(mut ctx, unifo_request_options(t, request), true) >= 0 {
				has_body = true
				break
			}
		}
		if !has_body {
			return none
		}
		property := c.unifo_option(t, node, 'method').property
		if property >= 0 {
			reported = t.node(property, .key)?
		}
	}
	return Finding{
		stmt:       c.es_tree_position(t, reported)
		message_id: 'no-invalid-fetch-options'
		data:       {
			'method': method
		}
	}
}

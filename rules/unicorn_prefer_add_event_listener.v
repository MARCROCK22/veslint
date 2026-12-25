module rules

import estree
import json2
import time

// Port of the `unicorn/prefer-add-event-listener` rule of eslint-plugin-unicorn 81.0.2, with its option
// (`excludedPackages`) and its fix.

const unevael_messages = {
	'prefer-add-event-listener': 'Prefer `{{replacement}}` over `{{method}}`.{{extra}}'
}

const unevael_beforeunload = " Use `event.preventDefault(); event.returnValue = 'foo'` to trigger the prompt."
const unevael_message = " Note that there is difference between `SharedWorker#onmessage` and `SharedWorker#addEventListener('message')`."
const unevael_error = " Note that there is difference between `{window,element}.onerror` and `{window,element}.addEventListener('error')`."

// unevael_dom_events are the names of shared/dom-events.js.
const unevael_dom_events = [
	// Mouse events
	'click',
	'rightclick',
	'dblclick',
	'auxclick',
	'mousedown',
	'mouseup',
	'mouseover',
	'mouseout',
	'mousemove',
	'mouseenter',
	'mouseleave',
	'mousecancel',
	// Selection events
	'selectionchange',
	'selectstart',
	// Wheel events
	'wheel',
	// Key events
	'keypress',
	'keydown',
	'keyup',
	// Focus
	'blur',
	'focus',
	'deactivate',
	'focusin',
	'focusout',
	// Forms
	'change',
	'reset',
	'select',
	'submit',
	'input',
	'propertychange',
	// Drag and drop
	'dragstart',
	'drag',
	'dragenter',
	'dragover',
	'dragleave',
	'drop',
	'dragend',
	// Touch events
	'touchstart',
	'touchmove',
	'touchend',
	'touchcancel',
	// Misc
	'beforeunload',
	'consolemessage',
	'contextmenu',
	'devicechange',
	'devicemotion',
	'deviceorientation',
	'DOMContentLoaded',
	'error',
	'help',
	'load',
	'losecapture',
	'orientationchange',
	'readystatechange',
	'resize',
	'scroll',
	'unload',
	// Media events
	'canplay',
	'canplaythrough',
	'durationchange',
	'emptied',
	'ended',
	'loadeddata',
	'loadedmetadata',
	'pause',
	'play',
	'playing',
	'progress',
	'ratechange',
	'seeked',
	'seeking',
	'stalled',
	'suspend',
	'timeupdate',
	'volumechange',
	'waiting',
	// Media Source Extensions events
	'sourceopen',
	'sourceended',
	'sourceclosed',
	'abort',
	'update',
	'updatestart',
	'updateend',
	// History events
	'hashchange',
	'pagehide',
	'pageshow',
	'popstate',
	// Copy and Paste
	'copy',
	'paste',
	'cut',
	'beforecopy',
	'beforecut',
	'beforepaste',
	// Online and offline events
	'online',
	'offline',
	// Worker events
	'message',
	'connect',
	// Service Worker events
	'install',
	'activate',
	'fetch',
	'foreignfetch',
	'messageerror',
	'statechange',
	'updatefound',
	'controllerchange',
	// CSS animation and transition events, with their vendor prefixes
	'webkitAnimationStart',
	'oanimationstart',
	'animationstart',
	'webkitAnimationEnd',
	'oanimationend',
	'animationend',
	'webkitAnimationIteration',
	'oanimationiteration',
	'animationiteration',
	'webkitTransitionEnd',
	'otransitionend',
	'transitionend',
	// Pointer events
	'pointerdown',
	'pointerup',
	'pointercancel',
	'pointermove',
	'pointerover',
	'pointerout',
	'pointerenter',
	'pointerleave',
	'gotpointercapture',
	'lostpointercapture',
	// IE specific events
	'MSGestureChange',
	'MSGestureEnd',
	'MSGestureHold',
	'MSGestureStart',
	'MSGestureTap',
	'MSGotPointerCapture',
	'MSInertiaStart',
	'MSLostPointerCapture',
	'MSPointerCancel',
	'MSPointerDown',
	'MSPointerEnter',
	'MSPointerHover',
	'MSPointerLeave',
	'MSPointerMove',
	'MSPointerOut',
	'MSPointerOver',
	'MSPointerUp',
	// Native IMEs/input tools events
	'text',
	'textinput',
	'textInput',
	'compositionstart',
	'compositionupdate',
	'compositionend',
	'beforeinput',
	// Webview tag events
	'exit',
	'loadabort',
	'loadcommit',
	'loadredirect',
	'loadstart',
	'loadstop',
	'responsive',
	'sizechanged',
	'unresponsive',
	// Page Visibility API
	'visibilitychange',
	// LocalStorage event
	'storage',
	// DOM Level 2 mutation events
	'DOMSubtreeModified',
	'DOMNodeInserted',
	'DOMNodeRemoved',
	'DOMNodeRemovedFromDocument',
	'DOMNodeInsertedIntoDocument',
	'DOMAttrModified',
	'DOMCharacterDataModified',
	// Print events
	'beforeprint',
	'afterprint',
	// Web app manifest events
	'beforeinstallprompt',
	'appinstalled',
	// React's DOMEventNames.js
	'afterblur',
	'beforeblur',
	'cancel',
	'close',
	'dragexit',
	'encrypted',
	'fullscreenchange',
	'invalid',
	'toggle',
	'search',
	'open',
	'show',
]

// unevael_options are the packages of `excludedPackages`.
fn unevael_options(options []json2.Any) ![]string {
	o := option_object(unicorn_prefer_add_event_listener, options, ['excludedPackages'])!
	if 'excludedPackages' !in o.values {
		return ['koa', 'sax']
	}
	packages := o.string_list('excludedPackages')!
	for i, name in packages {
		// ajv's uniqueItems of strings keeps the places in a plain object, where `__proto__` is not a
		// property: a repeated `__proto__` passes (as in rules/json_schema.v).
		if name != '__proto__' && name in packages[..i] {
			return error('option `excludedPackages` of `${unicorn_prefer_add_event_listener}` must have unique items')
		}
	}
	return packages
}

fn (mut c Checker) lint_unicorn_prefer_add_event_listener(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	excluded := unevael_options(c.rule_options(unicorn_prefer_add_event_listener))!
	t := c.es_tree(root, abs_path) or { return findings }
	// The statements of a .svelte file's scripts are those of the Program here.
	if (t.list(t.root, .body) or { []int{} }).any(unc_is_import_of(t, it, excluded)) {
		return findings
	}
	tokens := c.un_tokens(t)
	for step in t.steps() {
		node := step.node
		if !step.leave {
			// An excluded `require()` only affects assignments visited after the call.
			if t.typ(node) == .call_expression && unc_is_require_of(t, node, excluded) {
				break
			}
			continue
		}
		if t.typ(node) != .assignment_expression {
			continue
		}
		stats.checked++
		if finding := c.unevael_assignment(root, t, tokens, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (mut c Checker) unevael_assignment(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, node int) ?Finding {
	member := t.node(node, .left)?
	assigned := t.node(node, .right)?
	if t.typ(member) != .member_expression || (t.flag(member, .computed) or { false }) {
		return none
	}
	property := t.node(member, .property)?
	// `memberExpression.property.name`: the name of a private identifier too.
	method := t.string_of(property, .name)?
	if !method.starts_with('on') {
		return none
	}
	event := method[2..]
	if event !in unevael_dom_events {
		return none
	}
	mut replacement := 'addEventListener'
	mut extra := ''
	mut fixes := []Fix{}
	if c.unevael_is_clearing(t, assigned) {
		replacement = 'removeEventListener'
	} else if event == 'beforeunload' && !unevael_should_fix_before_unload(t, assigned) {
		extra = unevael_beforeunload
	} else if event == 'message' {
		extra = unevael_message
	} else if event == 'error' {
		extra = unevael_error
	} else if c.unevael_can_fix(root, t, tokens, node, member, assigned) {
		object := t.node(member, .object)?
		mut listener := c.un_text(t, assigned)
		if c.un_is_parenthesized(t, tokens, assigned) {
			listener = '(${listener})'
		}
		text := c.unb_member_object_text(t, tokens, object, node)
		fixes << fix_replace_range(t.nodes[node].start, t.nodes[node].end, "${text}.addEventListener('${event}', ${listener})")
		fixes << c.unb_fix_space_around_keyword(t, tokens, node)
	}
	has_fix, fix := c.merge_fixes(fixes) or { false, Fix{} }
	return Finding{
		stmt:       c.es_tree_position(t, property)
		message_id: 'prefer-add-event-listener'
		data:       {
			'replacement': replacement
			'method':      method
			'extra':       extra
		}
		has_fix:    has_fix
		fix:        fix
	}
}

// unevael_is_clearing ports isClearing: `as`, `satisfies` and `!` are erased at compile time, `null as
// never` still clears the handler.
fn (c &Checker) unevael_is_clearing(t &estree.EsTree, assigned int) bool {
	node := un_unwrap_ts_expression(t, assigned)
	return unb_is_undefined_value(t, node) || c.unb_is_null_literal(t, node)
}

// unevael_should_fix_before_unload ports shouldFixBeforeUnload.
fn unevael_should_fix_before_unload(t &estree.EsTree, assigned int) bool {
	if t.typ(assigned) !in [.arrow_function_expression, .function_expression] {
		return false
	}
	body := t.node(assigned, .body) or { return false }
	return t.typ(body) == .block_statement
		&& unc_function_body_returns(t, body).all(t.node(it, .argument) == none)
}

// unevael_can_fix is the condition of the fix.
fn (mut c Checker) unevael_can_fix(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, node int, member int, assigned int) bool {
	if (t.string_of(node, .operator) or { '' }) != '='
		|| !un_is_type(t, t.nodes[node].parent, .expression_statement)
		|| un_is_node_value_not_function(t, assigned) {
		return false
	}
	// An IDL event handler can cancel the event by returning false.
	if c.unevael_handler_can_return_false(root, t, assigned) {
		return false
	}
	// The assignment is rebuilt from two operands, so comments outside the copied ranges would be lost.
	object := t.node(member, .object) or { return false }
	if c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
		c.unb_parenthesized_range(t, tokens, object),
		unb_node_range(t, assigned),
	], false) {
		return false
	}
	return !c.unevael_is_assigned_more_than_once(t, node, member)
}

// unevael_handler_can_return_false ports handlerCanReturnFalse.
fn (mut c Checker) unevael_handler_can_return_false(root C.vt_node, t &estree.EsTree, assigned int) bool {
	expression := un_unwrap_ts_expression(t, assigned)
	mut callback := c.unc_function_from_identifier(root, t, expression)
	if callback < 0 {
		callback = expression
	}
	if !unb_is_function(t, callback) || (t.flag(callback, .async) or { false })
		|| (t.flag(callback, .generator) or { false }) {
		return false
	}
	body := t.node(callback, .body) or { return false }
	if t.typ(body) != .block_statement {
		return c.unevael_could_return_false(root, t, body)
	}
	for statement in unc_function_body_returns(t, body) {
		if argument := t.node(statement, .argument) {
			if c.unevael_could_return_false(root, t, argument) {
				return true
			}
		}
	}
	return false
}

fn (mut c Checker) unevael_could_return_false(root C.vt_node, t &estree.EsTree, node int) bool {
	result := c.unb_static_value_for_control_flow(root, t, node) or { return true }
	return result.value.kind == .boolean_ && !result.value.boolean
}

// unevael_is_assigned_more_than_once ports isAssignedMoreThanOnce: another assignment of the file, at
// any depth, writes the same property of the same receiver, so a later `on* = null` would no longer
// remove the listener of the fix.
fn (mut c Checker) unevael_is_assigned_more_than_once(t &estree.EsTree, node int, member int) bool {
	for other in 0 .. t.nodes.len {
		if other == node || t.typ(other) != .assignment_expression {
			continue
		}
		if c.un_is_same_reference(t, t.node(other, .left) or { continue }, member) {
			return true
		}
	}
	return false
}

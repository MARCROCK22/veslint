module svelte_compiler

import acorn { Comment, P }
import svelte

// Component is a .svelte file as the compiler's analysis gets it: the template (a Fragment),
// the instance and module scripts (Script nodes whose `content` is a Program), the <style>
// (a StyleSheet, see css_parse.v) and <svelte:options>, in one Tree.
@[heap]
pub struct Component {
pub mut:
	t        Tree
	src      string
	fragment int = -1
	instance int = -1
	module   int = -1
	css      int = -1
	options  int = -1
	ts       bool
	// parse_warnings: the warnings of the parse phase (svelte/compiler.v).
	parse_warnings []svelte.CWarning
	// ts_error: the error of remove_typescript_nodes, which runs right before the analysis.
	ts_error ?CompileError
	// style_comment: the Comment right before the <style> (content.comment), -1 if none.
	style_comment int = -1
	// css_content_start / css_content_end: the range of the <style>'s content.
	css_content_start int
	css_content_end   int
}

// CompileError is an error of the compiler (what `compile()` throws): its diagnostic and range
// (no_pos when it has none).
pub struct CompileError {
	Error
pub:
	diag  Diag
	start int = no_pos
	end   int = no_pos
}

pub fn (e CompileError) msg() string {
	return e.diag.message
}

fn compile_err(d Diag, start int, end int) IError {
	return CompileError{
		diag:  d
		start: start
		end:   end
	}
}

// Builder makes a Component of what the compiler's parser gives (svelte.parse_component).
struct Builder {
mut:
	c  &Component
	ca &svelte.CAst
	// ts_err: the first error of remove_typescript_nodes (typescript.v), and the nodes around the one
	// it is at.
	ts_err ?CompileError
	path   []int
	// es5: the scripts are what TypeScript gives for an ES5 target (es5.v).
	es5       bool
	es5_temps int
}

// build_component parses a component as compile() does (parse, then remove_typescript_nodes). `es5`:
// its scripts are to be read as TypeScript gives them for an ES5 target (es5.v).
pub fn build_component(source string, es5 bool) !&Component {
	mut ast := svelte.CAst{
		var_only: es5
	}
	mut failure := ?svelte.CompileError(none)
	svelte.parse_component(mut ast, source) or {
		if err is svelte.CompileError {
			failure = err
		} else {
			return err
		}
	}
	mut c := &Component{
		src:            source
		ts:             ast.ts
		parse_warnings: ast.warnings
	}
	c.t.nodes = unsafe { ast.js }
	for cm in ast.comments {
		c.t.comments << Comment{
			block: cm.block
			start: cm.start
			end:   cm.end
			value: cm.value
		}
	}
	mut b := Builder{
		c:   c
		ca:  &ast
		es5: es5
	}
	ca := b.ca
	if ca.css >= 0 {
		// The parser stops at its first error: one of the <style> is before what comes after it.
		c.css = b.stylesheet(ca.nodes[ca.css])!
	}
	if e := failure {
		mut thrown := e
		if without_ts := ca.without_ts {
			b.stylesheet_error(ca.ts_css) or { thrown = without_ts }
		}
		return compile_err(Diag{
			code:    thrown.code
			message: thrown.message
		}, thrown.pos, thrown.pos)
	}
	c.fragment = b.fragment(ca.fragment, false)!
	if ca.options >= 0 {
		c.options = b.template_node(ca.options)!
	}
	b.validate_options()!
	if ca.instance >= 0 {
		c.instance = b.script(ca.instance)!
	}
	if ca.module >= 0 {
		c.module = b.script(ca.module)!
	}
	if ca.css >= 0 {
		before := b.comments_before(ca.nodes[ca.css].start)
		c.style_comment = if before.len > 0 { before[0] } else { -1 }
	}
	for script in [c.instance, c.module] {
		if script < 0 {
			continue
		}
		// The Program gets the HTML comments before the <script> as leading comments (element.js).
		before := b.comments_before(c.t.nodes[script].start)
		if before.len > 0 {
			mut leading := []int{}
			for cm in before.reverse() {
				c.t.comments << Comment{
					block: false
					start: c.t.nodes[cm].start
					end:   c.t.nodes[cm].end
					value: c.t.text(cm, .data)
				}
				leading << c.t.comments.len - 1
			}
			prog := c.t.get(script, .content)
			c.t.nodes[prog].leading = leading
		}
	}
	c.ts_error = b.ts_err
	return c
}

// comments_before are the Comments right before a top-level <script> or <style> starting at
// `start`, the nearest first: only white space may be between them, not another <script> or
// <style> (which the fragment does not hold: it leaves a gap).
fn (b &Builder) comments_before(start int) []int {
	t := &b.c.t
	nodes := t.list(b.c.fragment, .nodes)
	mut comments := []int{}
	mut next_start := start
	for i := nodes.len - 1; i >= 0; i-- {
		n := nodes[i]
		if t.nodes[n].start >= start {
			continue
		}
		if t.nodes[n].end != next_start {
			break
		}
		next_start = t.nodes[n].start
		if t.typ(n) == 'Comment' {
			comments << n
		} else if t.typ(n) != 'Text' || svelte.js_trim(t.text(n, .data)) != '' {
			break
		}
	}
	return comments
}

// ---------------------------------------------------------------------------------------------
// Template.

fn (mut b Builder) fragment(f int, transparent bool) !int {
	i := b.c.t.new_node('Fragment', no_pos, no_pos)
	mut nodes := []int{}
	for n in b.ca.fragments[f] {
		nodes << b.template_node(n)!
	}
	b.c.t.set_list(i, .nodes, nodes)
	b.c.t.set_flag(i, .transparent, transparent)
	return i
}

fn (mut b Builder) opt_fragment(f int) !int {
	return if f < 0 { -1 } else { b.fragment(f, false)! }
}

fn (mut b Builder) template_node(n int) !int {
	cn := b.ca.nodes[n]
	typ := cn.typ.name()
	i := b.c.t.new_node(typ, cn.start, cn.end)
	match cn.typ {
		.text {
			b.c.t.set_str(i, .data, cn.data)
			b.c.t.set_str(i, .raw, cn.raw)
		}
		.comment {
			b.c.t.set_str(i, .data, cn.data)
		}
		.expression_tag, .html_tag, .render_tag, .attach_tag, .spread_attribute {
			b.c.t.set_node(i, .expression, b.expr(cn.expression)!)
		}
		.debug_tag {
			mut ids := []int{}
			for e in cn.identifiers {
				ids << b.expr(e)!
			}
			b.c.t.set_list(i, .identifiers, ids)
		}
		.const_tag {
			id := b.expr(cn.decl_id)!
			init := b.expr(cn.decl_init)!
			decl := b.c.t.new_node('VariableDeclaration', cn.decl_start, cn.decl_end)
			b.c.t.set_str(decl, .kind, 'const')
			d := b.c.t.new_node('VariableDeclarator', b.c.t.nodes[id].start, cn.declarator_end)
			b.c.t.set_node(d, .id, id)
			b.c.t.set_node(d, .init, init)
			b.c.t.set_list(decl, .declarations, [d])
			b.c.t.set_node(i, .declaration, decl)
		}
		.declaration_tag {
			b.c.t.set_node(i, .declaration, b.javascript(cn.declaration))
		}
		.if_block {
			b.c.t.set_flag(i, .elseif, cn.elseif)
			b.c.t.set_node(i, .test, b.expr(cn.expression)!)
			b.c.t.set_node(i, .consequent, b.fragment(cn.consequent, false)!)
			b.c.t.set_node(i, .alternate, b.opt_fragment(cn.alternate)!)
		}
		.each_block {
			b.c.t.set_node(i, .expression, b.expr(cn.expression)!)
			b.c.t.set_node(i, .body, b.fragment(cn.body, false)!)
			b.c.t.set_node(i, .context, if cn.context >= 0 { b.expr(cn.context)! } else { -1 })
			if cn.has_index {
				b.c.t.set_str(i, .index, cn.index)
			}
			if cn.key >= 0 {
				b.c.t.set_node(i, .key, b.expr(cn.key)!)
			}
			if cn.fallback >= 0 {
				b.c.t.set_node(i, .fallback, b.fragment(cn.fallback, false)!)
			}
		}
		.await_block {
			b.c.t.set_node(i, .expression, b.expr(cn.expression)!)
			value := if cn.await_value >= 0 { b.expr(cn.await_value)! } else { -1 }
			err_pat := if cn.await_error >= 0 { b.expr(cn.await_error)! } else { -1 }
			b.c.t.set_node(i, .value, value)
			b.c.t.set_node(i, .error, err_pat)
			b.c.t.set_node(i, .pending, b.opt_fragment(cn.pending)!)
			b.c.t.set_node(i, .then, b.opt_fragment(cn.then)!)
			b.c.t.set_node(i, .catch_, b.opt_fragment(cn.catch_)!)
		}
		.key_block {
			b.c.t.set_node(i, .expression, b.expr(cn.expression)!)
			b.c.t.set_node(i, .fragment, b.fragment(cn.body, false)!)
		}
		.snippet_block {
			b.c.t.set_node(i, .expression, b.expr(cn.expression)!)
			mut params := []int{}
			for e in cn.parameters {
				params << b.expr(e)!
			}
			b.c.t.set_list(i, .parameters, params)
			b.c.t.set_node(i, .body, b.fragment(cn.body, false)!)
		}
		.attribute {
			b.c.t.set_str(i, .name, cn.name)
			b.attr_value(i, cn)!
		}
		.style_directive {
			b.c.t.set_str(i, .name, cn.name)
			b.attr_value(i, cn)!
			b.c.t.set(i, P{
				key:  .modifiers
				kind: .strs
				strs: cn.modifiers
			})
		}
		.bind_directive, .on_directive, .class_directive, .transition_directive,
		.animate_directive,
		.use_directive, .let_directive {
			b.c.t.set_str(i, .name, cn.name)
			b.c.t.set_node(i, .expression, if cn.expression >= 0 {
				b.expr(cn.expression)!
			} else {
				-1
			})
			b.c.t.set(i, P{
				key:  .modifiers
				kind: .strs
				strs: cn.modifiers
			})
			if cn.typ == .transition_directive {
				b.c.t.set_flag(i, .intro, cn.intro)
				b.c.t.set_flag(i, .outro, cn.outro)
			}
		}
		else {
			if cn.typ.is_element() || cn.typ == .svelte_options {
				b.c.t.set_str(i, .name, cn.name)
				mut attrs := []int{}
				for a in cn.attributes {
					attrs << b.template_node(a)!
				}
				b.c.t.set_list(i, .attributes, attrs)
				if cn.fragment >= 0 {
					b.c.t.set_node(i, .fragment, b.fragment(cn.fragment, cn.typ != .svelte_options)!)
				}
				if cn.typ == .svelte_element && cn.expression >= 0 {
					b.c.t.set_node(i, .tag, b.expr(cn.expression)!)
				}
				if cn.typ == .svelte_component && cn.expression >= 0 {
					b.c.t.set_node(i, .expression, b.expr(cn.expression)!)
				}
			}
		}
	}
	return i
}

// attr_value sets the `value` of an Attribute or StyleDirective: true, one ExpressionTag, or a
// list of Text and ExpressionTag nodes.
fn (mut b Builder) attr_value(i int, cn svelte.CNode) ! {
	match cn.value_kind {
		.true_ {
			b.c.t.set_flag(i, .value, true)
		}
		.node {
			b.c.t.set_node(i, .value, b.template_node(cn.value[0])!)
		}
		.array {
			mut vs := []int{}
			for v in cn.value {
				vs << b.template_node(v)!
			}
			b.c.t.set_list(i, .value, vs)
		}
		.none {}
	}
}

fn (mut b Builder) script(s int) !int {
	cn := b.ca.nodes[s]
	i := b.c.t.new_node('Script', cn.start, cn.end)
	b.c.t.set_str(i, .context, if cn.script_module { 'module' } else { 'default' })
	mut attrs := []int{}
	for a in cn.attributes {
		attrs << b.template_node(a)!
	}
	b.c.t.set_list(i, .attributes, attrs)
	prog := b.javascript(cn.program)
	if b.es5 {
		b.es5_script(prog)
	}
	b.c.t.set_node(i, .content, prog)
	return i
}

// javascript is a node acorn read, without its TypeScript.
fn (mut b Builder) javascript(node int) int {
	return if b.c.ts { b.remove_typescript(node) } else { node }
}

fn (mut b Builder) expr(e int) !int {
	if e < 0 {
		return -1
	}
	ce := b.ca.exprs[e]
	if ce.node >= 0 {
		return b.javascript(ce.node)
	}
	// Made by the compiler: bind:x / class:x without value, this="…", an identifier it reads itself.
	if ce.kind == .literal {
		i := b.c.t.new_node('Literal', ce.start, ce.end)
		b.c.t.set_str(i, .value, ce.name)
		b.c.t.set_str(i, .raw, ce.raw)
		return i
	}
	i := b.c.t.new_node('Identifier', ce.start, ce.end)
	b.c.t.set_str(i, .name, ce.name)
	return i
}

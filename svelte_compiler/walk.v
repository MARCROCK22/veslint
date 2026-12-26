module svelte_compiler

import acorn { Key }

// zimmerframe's walk visits every property of a node whose value is a node or an array of nodes,
// in the order of the object's keys (the order acorn and the Svelte parser create them in).
// child_keys gives that order per node type; children the child nodes in it.

fn child_keys(typ string) []Key {
	return match typ {
		// ESTree (acorn's key order)
		'Program', 'BlockStatement', 'StaticBlock', 'ClassBody' { [Key.body] }
		'ExpressionStatement', 'ChainExpression', 'ParenthesizedExpression' { [Key.expression] }
		'WithStatement' { [Key.object, .body] }
		'ReturnStatement', 'ThrowStatement', 'UnaryExpression', 'UpdateExpression', 'SpreadElement',
		'RestElement', 'AwaitExpression', 'YieldExpression' {
			[Key.argument]
		}
		'LabeledStatement' { [Key.body, .label] }
		'BreakStatement', 'ContinueStatement' { [Key.label] }
		'IfStatement', 'ConditionalExpression' { [Key.test, .consequent, .alternate] }
		'SwitchStatement' { [Key.discriminant, .cases] }
		'SwitchCase' { [Key.consequent, .test] }
		'TryStatement' { [Key.block, .handler, .finalizer] }
		'CatchClause' { [Key.param, .body] }
		'WhileStatement' { [Key.test, .body] }
		'DoWhileStatement' { [Key.body, .test] }
		'ForStatement' { [Key.init, .test, .update, .body] }
		'ForInStatement', 'ForOfStatement' { [Key.left, .right, .body] }
		'FunctionDeclaration', 'FunctionExpression', 'ArrowFunctionExpression' {
			[Key.id, .params, .body]
		}
		'VariableDeclaration' { [Key.declarations] }
		'VariableDeclarator' { [Key.id, .init] }
		'ClassDeclaration', 'ClassExpression' { [Key.id, .super_class, .body] }
		'MethodDefinition', 'PropertyDefinition', 'Property' { [Key.key, .value] }
		'ArrayExpression', 'ArrayPattern' { [Key.elements] }
		'ObjectExpression', 'ObjectPattern' { [Key.properties] }
		'BinaryExpression', 'LogicalExpression', 'AssignmentExpression', 'AssignmentPattern' {
			[Key.left, .right]
		}
		'CallExpression', 'NewExpression' { [Key.callee, .arguments] }
		'MemberExpression' { [Key.object, .property] }
		'SequenceExpression' { [Key.expressions] }
		'TemplateLiteral' { [Key.expressions, .quasis] }
		'TaggedTemplateExpression' { [Key.tag, .quasi] }
		'ImportExpression' { [Key.source, .options] }
		'MetaProperty' { [Key.meta, .property] }
		'ImportDeclaration' { [Key.specifiers, .source] }
		'ImportSpecifier' { [Key.imported, .local] }
		'ImportDefaultSpecifier', 'ImportNamespaceSpecifier' { [Key.local] }
		'ExportNamedDeclaration' { [Key.declaration, .specifiers, .source] }
		'ExportSpecifier' { [Key.local, .exported] }
		'ExportDefaultDeclaration' { [Key.declaration] }
		'ExportAllDeclaration' { [Key.exported, .source] }
		// template (the Svelte parser's key order)
		'Fragment' { [Key.nodes] }
		'RegularElement', 'Component', 'SlotElement', 'TitleElement', 'SvelteHead', 'SvelteWindow',
		'SvelteDocument', 'SvelteBody', 'SvelteSelf', 'SvelteFragment', 'SvelteBoundary',
		'SvelteOptions' {
			[Key.attributes, .fragment]
		}
		'SvelteElement' { [Key.attributes, .fragment, .tag] }
		'SvelteComponent' { [Key.attributes, .fragment, .expression] }
		'Attribute', 'StyleDirective' { [Key.value] }
		'ExpressionTag', 'HtmlTag', 'RenderTag', 'AttachTag', 'SpreadAttribute', 'BindDirective',
		'OnDirective', 'ClassDirective', 'TransitionDirective', 'AnimateDirective', 'UseDirective',
		'LetDirective' {
			[Key.expression]
		}
		'DebugTag' { [Key.identifiers] }
		'ConstTag', 'DeclarationTag' { [Key.declaration] }
		'IfBlock' { [Key.test, .consequent, .alternate] }
		'EachBlock' { [Key.expression, .body, .context, .key, .fallback] }
		'AwaitBlock' { [Key.expression, .value, .error, .pending, .then, .catch_] }
		'KeyBlock' { [Key.expression, .fragment] }
		'SnippetBlock' { [Key.expression, .parameters, .body] }
		// CSS
		'StyleSheet' { [Key.attributes, .children] }
		'Rule' { [Key.prelude, .block] }
		'Atrule' { [Key.block] }
		'Block', 'SelectorList', 'ComplexSelector' { [Key.children] }
		'RelativeSelector' { [Key.combinator, .selectors] }
		'PseudoClassSelector', 'PseudoElementSelector' { [Key.args] }
		else { []Key{} }
	}
}

// children are the child nodes of `i` in the order zimmerframe visits them.
pub fn (t &Tree) children(i int) []int {
	mut out := []int{}
	for k in child_keys(t.nodes[i].typ) {
		p := t.prop(i, k) or { continue }
		if p.kind == .node && p.idx >= 0 {
			out << p.idx
		} else if p.kind == .list {
			for item in p.list {
				if item >= 0 {
					out << item
				}
			}
		}
	}
	return out
}

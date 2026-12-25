module rules

import estree

// Helpers that the ports of the `@stylistic/jsx-*` rules of @stylistic/eslint-plugin 6.1.1 share
// (shared/utils/ast of eslint-stylistic), on the ESTree and the tokens of typescript-estree. What
// these rules have in common with those of eslint-plugin-react, from which they come, is in
// react_layout.v (rea_*) and jsx_ast_utils.v (jau_*).

// SjxFile is what the rules read of a file.
@[heap]
struct SjxFile {
	t      &estree.EsTree
	tokens &SourceTokens
}

// sjx_file is the SjxFile of the file being linted, none when it has syntax errors.
fn (mut c Checker) sjx_file(root C.vt_node, abs_path string) ?&SjxFile {
	t := c.es_tree(root, abs_path)?
	return &SjxFile{
		t:      t
		tokens: c.un_tokens(t)
	}
}

fn (f &SjxFile) start(node int) int {
	return f.t.nodes[node].start
}

fn (f &SjxFile) end(node int) int {
	return f.t.nodes[node].end
}

fn (f &SjxFile) text(node int) string {
	return rh_text(f.t, node)
}

// value_of is the `value` of a token or a comment.
fn (f &SjxFile) value_of(token SourceToken) string {
	text := f.t.src[token.start..token.end]
	return match token.kind {
		.line_comment { text[2..] }
		.block_comment { text[2..text.len - 2] }
		.private_identifier { text[1..] }
		else { text }
	}
}

// is_first_in_line ports isNodeFirstInLine: the token before the node that is no text ending in a
// line of white space (getFirstNodeInLine) is in another line.
fn (f &SjxFile) is_first_in_line(node int) bool {
	mut at := f.start(node)
	for {
		token := f.tokens.before(at, false) or { return false }
		if token.kind != .jsx_text
			|| !rea_is_blank(f.t.src[token.start..token.end].all_after_last('\n')) {
			return rea_line_of(f.t, token.end) != rea_start_line(f.t, node)
		}
		at = token.start
	}
	return false
}

// is_parenthesized ports isParenthesized for a node that is not in the parentheses of the syntax of
// its parent (getParentSyntaxParen): the tokens around it are `(` and `)`.
fn (f &SjxFile) is_parenthesized(node int) bool {
	previous := f.tokens.before(f.start(node), false) or { return false }
	next := f.tokens.after(f.end(node), false) or { return false }
	return previous.kind == .punctuator && f.value_of(previous) == '('
		&& next.kind == .punctuator && f.value_of(next) == ')'
}

// line_breaks_fix is the fix of a node that takes a line break before it, after it or both.
fn (f &SjxFile) line_breaks_fix(node int, before bool, after bool) Fix {
	opening := if before { '\n' } else { '' }
	closing := if after { '\n' } else { '' }
	return fix_replace_range(f.start(node), f.end(node), opening + f.text(node) + closing)
}

// sjx_prop_name ports getPropName: `a`, `a:b`, or the text of what is spread.
fn sjx_prop_name(t &estree.EsTree, attribute int) string {
	if t.typ(attribute) == .jsx_spread_attribute {
		return rh_text(t, rh_child(t, attribute, .argument))
	}
	return jau_prop_name(t, attribute)
}

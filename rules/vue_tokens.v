module rules

import vue

// The template token store (parserServices.getTemplateBodyTokenStore(): ESLint's TokenStore on
// the document's tokens and comments, vue-eslint-parser's copy of it). The document's tokens and
// comments are both sorted by start. `include_comments` is TokenStore's `includeComments: true`,
// which also gives the HTML comments; the comments-only queries of the original
// (getCommentsBefore/After/Inside) give only `Line` and `Block` comments (vue_is_js_comment).

// vue_lower_bound is the index of the first token that starts at or after `offset`.
fn vue_lower_bound(tokens []vue.Token, offset int) int {
	mut lo := 0
	mut hi := tokens.len
	for lo < hi {
		mid := (lo + hi) / 2
		if tokens[mid].start < offset {
			lo = mid + 1
		} else {
			hi = mid
		}
	}
	return lo
}

// pug_query asks the token store of a pug template (VueView.pug_tokens), whose tokens may overlap: what a
// query gives depends then on the index of the store. `start` and `end` are its limits, -1 for none, and `count`
// how many tokens it takes, -1 for all.
fn (c &Checker) pug_query(forward bool, start int, end int, comments bool, filter VindFilter, count int) []vue.Token {
	store := c.vue.pug_tokens
	doc := c.vue.doc
	from := if start < 0 { -1 } else { doc.utf16(start) }
	to := if end < 0 { -1 } else { doc.utf16(end) }
	return store.cursor(forward, from, to, comments, filter, 0, count).map(vue_store_token(&store.all[it]))
}

fn vue_store_token(t &VindTok) vue.Token {
	return vue.Token{
		typ:   t.typ
		start: t.start
		end:   t.end
		value: t.value
	}
}

fn vue_first_of(tokens []vue.Token) ?vue.Token {
	return if tokens.len > 0 { tokens[0] } else { none }
}

fn vue_whitespace_filter(skip_whitespace bool) VindFilter {
	return if skip_whitespace { VindFilter.not_ws } else { VindFilter.none_ }
}

// vue_tokens_in is getTokens(node): the tokens inside [start, end).
fn (c &Checker) vue_tokens_in(start int, end int) []vue.Token {
	if c.vue.pug_tokens != unsafe { nil } {
		return c.pug_query(true, start, end, false, .none_, -1)
	}
	tokens := c.vue.doc.tokens
	mut out := []vue.Token{}
	for i := vue_lower_bound(tokens, start); i < tokens.len && tokens[i].start < end; i++ {
		if tokens[i].end <= end {
			out << tokens[i]
		}
	}
	return out
}

// vue_tokens_with_comments_in is getTokens(node, {includeComments: true}).
fn (c &Checker) vue_tokens_with_comments_in(start int, end int) []vue.Token {
	if c.vue.pug_tokens != unsafe { nil } {
		return c.pug_query(true, start, end, true, .none_, -1)
	}
	mut out := c.vue_tokens_in(start, end)
	comments := c.vue.doc.comments
	for i := vue_lower_bound(comments, start); i < comments.len && comments[i].start < end; i++ {
		if comments[i].end <= end {
			out << comments[i]
		}
	}
	out.sort(a.start < b.start)
	return out
}

// vue_first_token_in is getFirstToken(node).
fn (c &Checker) vue_first_token_in(start int, end int) ?vue.Token {
	if c.vue.pug_tokens != unsafe { nil } {
		return vue_first_of(c.pug_query(true, start, end, false, .none_, 1))
	}
	tokens := c.vue.doc.tokens
	i := vue_lower_bound(tokens, start)
	if i < tokens.len && tokens[i].end <= end {
		return tokens[i]
	}
	return none
}

// vue_last_token_in is getLastToken(node).
fn (c &Checker) vue_last_token_in(start int, end int) ?vue.Token {
	if c.vue.pug_tokens != unsafe { nil } {
		return vue_first_of(c.pug_query(false, start, end, false, .none_, 1))
	}
	tokens := c.vue.doc.tokens
	mut i := vue_lower_bound(tokens, end) - 1
	for i >= 0 && tokens[i].end > end {
		i--
	}
	if i >= 0 && tokens[i].start >= start {
		return tokens[i]
	}
	return none
}

// vue_token_before is getTokenBefore(node, {includeComments, filter}): the last token that ends
// at or before `offset` (comments too with `include_comments`; with `skip_whitespace`, the filter
// that takes out HTMLWhitespace tokens).
fn (c &Checker) vue_token_before(offset int, include_comments bool, skip_whitespace bool) ?vue.Token {
	if c.vue.pug_tokens != unsafe { nil } {
		return vue_first_of(c.pug_query(false, -1, offset, include_comments,
			vue_whitespace_filter(skip_whitespace), 1))
	}
	mut best := ?vue.Token(none)
	tokens := c.vue.doc.tokens
	for i := vue_lower_bound(tokens, offset) - 1; i >= 0; i-- {
		if tokens[i].end > offset || (skip_whitespace && tokens[i].typ == 'HTMLWhitespace') {
			continue
		}
		best = tokens[i]
		break
	}
	if include_comments {
		comments := c.vue.doc.comments
		mut j := vue_lower_bound(comments, offset) - 1
		for j >= 0 && comments[j].end > offset {
			j--
		}
		if j >= 0 {
			if b := best {
				if comments[j].start > b.start {
					best = comments[j]
				}
			} else {
				best = comments[j]
			}
		}
	}
	return best
}

// vue_token_after is getTokenAfter(node, {includeComments, filter}): the first token that starts
// at or after `offset` (comments too with `include_comments`; with `skip_whitespace`, the filter
// that takes out HTMLWhitespace tokens).
fn (c &Checker) vue_token_after(offset int, include_comments bool, skip_whitespace bool) ?vue.Token {
	if c.vue.pug_tokens != unsafe { nil } {
		return vue_first_of(c.pug_query(true, offset, -1, include_comments,
			vue_whitespace_filter(skip_whitespace), 1))
	}
	mut best := ?vue.Token(none)
	tokens := c.vue.doc.tokens
	for i := vue_lower_bound(tokens, offset); i < tokens.len; i++ {
		if skip_whitespace && tokens[i].typ == 'HTMLWhitespace' {
			continue
		}
		best = tokens[i]
		break
	}
	if include_comments {
		comments := c.vue.doc.comments
		j := vue_lower_bound(comments, offset)
		if j < comments.len {
			if b := best {
				if comments[j].start < b.start {
					best = comments[j]
				}
			} else {
				best = comments[j]
			}
		}
	}
	return best
}

// vue_is_js_comment: a `Line` or `Block` comment (what isCommentToken takes), not an HTML one.
fn vue_is_js_comment(t vue.Token) bool {
	return t.typ in ['Line', 'Block', 'Shebang']
}

// vue_token_after_where is getTokenAfter(node, filter): the first token that starts at or after
// `offset` and passes the filter.
fn (c &Checker) vue_token_after_where(offset int, filter fn (vue.Token) bool) ?vue.Token {
	if c.vue.pug_tokens != unsafe { nil } {
		store := c.vue.pug_tokens
		for k in store.first_index(c.vue.doc.utf16(offset)) .. store.code.len {
			token := vue_store_token(&store.all[store.code[k]])
			if filter(token) {
				return token
			}
		}
		return none
	}
	tokens := c.vue.doc.tokens
	for i := vue_lower_bound(tokens, offset); i < tokens.len; i++ {
		if filter(tokens[i]) {
			return tokens[i]
		}
	}
	return none
}

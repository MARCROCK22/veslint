module globs

// is_glob ports is-glob 4.0.3 (strict), with is-extglob 2.1.1: whether a text has the characters of a
// pattern, as a user would write one (`a?` is only a name).
pub fn is_glob(s string) bool {
	if s == '' {
		return false
	}
	if is_extglob(s) || s[0] == `!` {
		return true
	}
	mut index := 0
	// -2: not looked for yet; -1: there is none.
	mut pipe := -2
	mut close_square := -2
	mut close_curly := -2
	mut close_paren := -2
	mut backslash := -2
	for index < s.len {
		c := s[index]
		next := if index + 1 < s.len { s[index + 1] } else { u8(0) }
		if c == `*` {
			return true
		}
		if next == `?` && c in [`]`, `.`, `+`, `)`] {
			return true
		}
		if close_square != -1 && c == `[` && next != `]` {
			if close_square < index {
				close_square = find_from(s, ']', index)
			}
			if close_square > index {
				if backslash == -1 || backslash > close_square {
					return true
				}
				backslash = find_from(s, '\\', index)
				if backslash == -1 || backslash > close_square {
					return true
				}
			}
		}
		if close_curly != -1 && c == `{` && next != `}` {
			close_curly = find_from(s, '}', index)
			if close_curly > index {
				backslash = find_from(s, '\\', index)
				if backslash == -1 || backslash > close_curly {
					return true
				}
			}
		}
		if close_paren != -1 && c == `(` && next == `?` && index + 2 < s.len
			&& s[index + 2] in [`:`, `!`, `=`] && (index + 3 >= s.len || s[index + 3] != `)`) {
			close_paren = find_from(s, ')', index)
			if close_paren > index {
				backslash = find_from(s, '\\', index)
				if backslash == -1 || backslash > close_paren {
					return true
				}
			}
		}
		if pipe != -1 && c == `(` && next != `|` {
			if pipe < index {
				pipe = find_from(s, '|', index)
			}
			if pipe != -1 && (pipe + 1 >= s.len || s[pipe + 1] != `)`) {
				close_paren = find_from(s, ')', pipe)
				if close_paren > pipe {
					backslash = find_from(s, '\\', pipe)
					if backslash == -1 || backslash > close_paren {
						return true
					}
				}
			}
		}
		if c == `\\` {
			index += 2
			close := match next {
				`{` { '}' }
				`(` { ')' }
				`[` { ']' }
				else { '' }
			}
			if close != '' {
				n := find_from(s, close, index)
				if n != -1 {
					index = n + 1
				}
			}
			if index < s.len && s[index] == `!` {
				return true
			}
		} else {
			index++
		}
	}
	return false
}

fn find_from(s string, part string, from int) int {
	return s.index_after(part, from) or { -1 }
}

// is_extglob ports is-extglob: an extended group (`@(a)`) that no backslash escapes.
fn is_extglob(s string) bool {
	mut i := 0
	for i < s.len {
		if s[i] == `\\` && i + 1 < s.len && s[i + 1] !in [`\n`, `\r`] {
			i += 2
			continue
		}
		if s[i] in [`@`, `?`, `!`, `+`, `*`] && i + 1 < s.len && s[i + 1] == `(` {
			for j := i + 2; j < s.len && s[j] !in [`\n`, `\r`]; j++ {
				if s[j] == `)` {
					return true
				}
			}
		}
		i++
	}
	return false
}

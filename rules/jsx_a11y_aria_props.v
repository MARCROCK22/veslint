module rules

import math

// Port of the `jsx-a11y/aria-props` rule of eslint-plugin-jsx-a11y 6.10.2: the attributes that start
// with `aria-` exist.

// jarp_distance is the edit distance of damerau-levenshtein 1.0.8, with swaps of two neighbours.
fn jarp_distance(a []u16, b []u16) int {
	mut matrix := [][]int{len: a.len + 1, init: []int{len: b.len + 1}}
	for i in 0 .. a.len + 1 {
		matrix[i][0] = i
	}
	for j in 0 .. b.len + 1 {
		matrix[0][j] = j
	}
	for i in 1 .. a.len + 1 {
		for j in 1 .. b.len + 1 {
			cost := if a[i - 1] == b[j - 1] { 0 } else { 1 }
			mut least := math.min(matrix[i - 1][j], matrix[i][j - 1]) + 1
			least = math.min(least, matrix[i - 1][j - 1] + cost)
			if i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1] {
				least = math.min(least, matrix[i - 2][j - 2] + cost)
			}
			matrix[i][j] = least
		}
	}
	return matrix[a.len][b.len]
}

// jarp_suggestions is getSuggestion: the two nearest attributes, at most two changes away.
fn jarp_suggestions(name string) []string {
	units := utf16_units(jau_upper(name))
	mut out := []string{}
	mut by_distance := [][]string{len: 3}
	for attribute in jxt_aria {
		distance := jarp_distance(units, utf16_units(attribute.name.to_upper_ascii()))
		if distance <= 2 {
			by_distance[distance] << attribute.name
		}
	}
	for names_at in by_distance {
		out << names_at
	}
	return if out.len > 2 { out[..2] } else { out }
}

fn jarp_check(mut c Checker, mut r JxaRule, node int) ! {
	name := jau_prop_name(r.t, node)
	if !name.starts_with('aria-') || jxt_aria.any(it.name == name) {
		return
	}
	suggestions := jarp_suggestions(name)
	hint := if suggestions.len > 0 { ' Did you mean to use ${suggestions.join(',')}?' } else { '' }
	c.jxa_report(mut r, node, '${name}: This attribute is an invalid ARIA attribute.${hint}')
}

fn (mut c Checker) lint_jsx_a11y_aria_props(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_attributes(jsx_a11y_aria_props, root, abs_path, jarp_check, mut stats)
}

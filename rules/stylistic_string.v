module rules

import jsregexp

// sty_string_length ports getStringLength of @stylistic/eslint-plugin 6.1.1
// (shared/utils/string.ts): the length of a string of printable ASCII characters, else its number
// of graphemes as Intl.Segmenter counts them.
fn sty_string_length(value string) int {
	if value.bytes().all(it >= 0x20 && it <= 0x7f) {
		return value.len
	}
	mut classes := StyGraphemeClasses{}
	return sty_grapheme_starts(jsregexp.utf16_code_points(utf16_units(value)).map(rune(it)), mut
		classes).len
}

// sty_grapheme_starts are the indexes of the code points that start a grapheme, as Intl.Segmenter
// segments them (the extended grapheme clusters of UAX #29 of Unicode 17, ICU 78.3; a lone
// surrogate is a code point like any other).
// `classes` are the compiled sets of code points, kept by the caller from one text to the next (they
// are compiled when a text first needs them).
fn sty_grapheme_starts(points []rune, mut classes StyGraphemeClasses) []int {
	if !classes.compiled && points.any(u32(it) >= 0x300) {
		classes.compile() or { return []int{len: points.len, init: index} }
	}
	mut starts := []int{cap: points.len}
	// The regional indicators right before the current point, whether the current point ends an
	// Extended_Pictographic Extend* ZWJ sequence, and the consonants and linkers of GB9c.
	mut regional := 0
	mut pict_sequence := false
	mut pict_before := false
	mut conjunct := StyConjunct.none
	mut before := StyGrapheme.other
	for i, point in points {
		kind := classes.kind(point)
		code := u32(point)
		consonant := kind == .other && sty_in_ranges(sty_indic_consonants, code)
		if i == 0 || (!(consonant && conjunct == .linker)
			&& sty_grapheme_break(before, kind, regional, pict_before)) {
			starts << i
		}
		// GB9c: a consonant, then extending marks with at least one linker, then a consonant.
		if consonant {
			conjunct = .consonant
		} else if conjunct != .none {
			if sty_in_ranges(sty_indic_linkers, code) {
				conjunct = .linker
			} else if kind !in [.extend, .zwj] || code == 0x200c {
				conjunct = .none
			}
		}
		regional = if kind == .regional { regional + 1 } else { 0 }
		// GB11: an Extended_Pictographic, then Extend*, then a ZWJ.
		pict_before = pict_sequence && kind == .zwj
		pict_sequence = kind == .pict || (pict_sequence && kind == .extend)
		before = kind
	}
	return starts
}

// StyConjunct is how far the Indic conjunct of GB9c is.
enum StyConjunct {
	none
	consonant
	linker
}

// sty_in_ranges tells whether the code point is in one of the ranges (pairs of bounds, in order).
fn sty_in_ranges(ranges []u32, code u32) bool {
	for i := 0; i < ranges.len; i += 2 {
		if code < ranges[i] {
			return false
		}
		if code <= ranges[i + 1] {
			return true
		}
	}
	return false
}

enum StyGrapheme {
	other
	cr
	lf
	control
	extend
	zwj
	regional
	prepend
	spacing
	l
	v
	t
	lv
	lvt
	pict
}

struct StyGraphemeClasses {
mut:
	compiled bool
	extend   jsregexp.RegexpProgram
	spacing  jsregexp.RegexpProgram
	control  jsregexp.RegexpProgram
	pict     jsregexp.RegexpProgram
}

fn (mut classes StyGraphemeClasses) compile() ! {
	classes.extend = jsregexp.regexp_compile('^[\\p{Grapheme_Extend}\\p{Emoji_Modifier}]$')!
	classes.spacing = jsregexp.regexp_compile('^\\p{Mc}$')!
	classes.control = jsregexp.regexp_compile('^(?:[\\p{Cc}\\p{Cf}\\p{Zl}\\p{Zp}]|(?=\\p{Cn})\\p{Default_Ignorable_Code_Point})$')!
	classes.pict = jsregexp.regexp_compile('^\\p{Extended_Pictographic}$')!
	classes.compiled = true
}

// kind is the Grapheme_Cluster_Break of a code point (with Extended_Pictographic).
fn (classes &StyGraphemeClasses) kind(r rune) StyGrapheme {
	code := u32(r)
	if code < 0x300 {
		return match true {
			code == 0x0d { .cr }
			code == 0x0a { .lf }
			code < 0x20, code >= 0x7f && code <= 0x9f, code == 0xad { .control }
			code == 0xa9, code == 0xae { .pict }
			else { .other }
		}
	}
	if code >= 0xd800 && code <= 0xdfff {
		return .other
	}
	text := r.str()
	match true {
		code == 0x200d { return .zwj }
		code >= 0x1f1e6 && code <= 0x1f1ff { return .regional }
		code >= 0x1100 && code <= 0x115f, code >= 0xa960 && code <= 0xa97c { return .l }
		code >= 0x1160 && code <= 0x11a7, code >= 0xd7b0 && code <= 0xd7c6 { return .v }
		code >= 0x11a8 && code <= 0x11ff, code >= 0xd7cb && code <= 0xd7fb { return .t }
		code >= 0xac00 && code <= 0xd7a3 {
			return if (code - 0xac00) % 28 == 0 { .lv } else { .lvt }
		}
		else {}
	}
	if code in sty_grapheme_prepend || (code >= 0x0600 && code <= 0x0605)
		|| (code >= 0x0890 && code <= 0x0891) || (code >= 0x111c2 && code <= 0x111c3)
		|| (code >= 0x11a84 && code <= 0x11a89) {
		return .prepend
	}
	if jsregexp.regexp_test(classes.extend, text) or { false } {
		return .extend
	}
	if jsregexp.regexp_test(classes.control, text) or { false } {
		return .control
	}
	if code in [u32(0x0e33), 0x0eb3] {
		return .spacing
	}
	if code !in sty_grapheme_not_spacing && (jsregexp.regexp_test(classes.spacing, text) or { false }) {
		return .spacing
	}
	if jsregexp.regexp_test(classes.pict, text) or { false } {
		return .pict
	}
	return .other
}

// The Prepend code points that are not in the ranges of StyGraphemeClasses.kind.
const sty_grapheme_prepend = [u32(0x06dd), 0x070f, 0x08e2, 0x0d4e, 0x110bd, 0x110cd, 0x113d1, 0x1193f,
	0x11941, 0x11a3a, 0x11d46, 0x11f02]

// The spacing marks (Mc) that are not SpacingMark.
const sty_grapheme_not_spacing = [u32(0x102b), 0x102c, 0x1038, 0x1062, 0x1063, 0x1064, 0x1067,
	0x1068, 0x1069, 0x106a, 0x106b, 0x106c, 0x106d, 0x1083, 0x1087, 0x1088, 0x1089, 0x108a, 0x108b,
	0x108c, 0x108f, 0x109a, 0x109b, 0x109c, 0x1a61, 0x1a63, 0x1a64, 0xaa7b, 0xaa7d, 0x11720, 0x11721]

// sty_grapheme_break tells whether UAX #29 breaks between two code points of these kinds.
fn sty_grapheme_break(before StyGrapheme, after StyGrapheme, regional int, pict_before bool) bool {
	if before == .cr && after == .lf {
		return false
	}
	if before in [.cr, .lf, .control] || after in [.cr, .lf, .control] {
		return true
	}
	if before == .l && after in [.l, .v, .lv, .lvt] {
		return false
	}
	if before in [.lv, .v] && after in [.v, .t] {
		return false
	}
	if before in [.lvt, .t] && after == .t {
		return false
	}
	if after in [.extend, .zwj, .spacing] || before == .prepend {
		return false
	}
	if pict_before && after == .pict {
		return false
	}
	if before == .regional && after == .regional && regional % 2 == 1 {
		return false
	}
	return true
}

// The code points of Indic_Conjunct_Break=Consonant, as ranges.
const sty_indic_consonants = [u32(0x0915), 0x0939, 0x0958, 0x095f, 0x0978, 0x097f, 0x0995, 0x09a8,
	0x09aa, 0x09b0, 0x09b2, 0x09b2, 0x09b6, 0x09b9, 0x09dc, 0x09dd, 0x09df, 0x09df, 0x09f0, 0x09f1,
	0x0a95, 0x0aa8, 0x0aaa, 0x0ab0, 0x0ab2, 0x0ab3, 0x0ab5, 0x0ab9, 0x0af9, 0x0af9, 0x0b15, 0x0b28,
	0x0b2a, 0x0b30, 0x0b32, 0x0b33, 0x0b35, 0x0b39, 0x0b5c, 0x0b5d, 0x0b5f, 0x0b5f, 0x0b71, 0x0b71,
	0x0c15, 0x0c28, 0x0c2a, 0x0c39, 0x0c58, 0x0c5a, 0x0d15, 0x0d3a, 0x1000, 0x102a, 0x103f, 0x103f,
	0x1050, 0x1055, 0x105a, 0x105d, 0x1061, 0x1061, 0x1065, 0x1066, 0x106e, 0x1070, 0x1075, 0x1081,
	0x108e, 0x108e, 0x1780, 0x17b3, 0x1a20, 0x1a54, 0x1b0b, 0x1b0c, 0x1b13, 0x1b33, 0x1b45, 0x1b4c,
	0x1b83, 0x1ba0, 0x1bae, 0x1baf, 0x1bbb, 0x1bbd, 0xa989, 0xa98b, 0xa98f, 0xa9b2, 0xa9e0, 0xa9e4,
	0xa9e7, 0xa9ef, 0xa9fa, 0xa9fe, 0xaa60, 0xaa6f, 0xaa71, 0xaa73, 0xaa7a, 0xaa7a, 0xaa7e, 0xaa7f,
	0xaae0, 0xaaea, 0xabc0, 0xabda, 0x10a00, 0x10a00, 0x10a10, 0x10a13, 0x10a15, 0x10a17, 0x10a19,
	0x10a35, 0x11103, 0x11126, 0x11144, 0x11144, 0x11147, 0x11147, 0x11380, 0x11389, 0x1138b, 0x1138b,
	0x1138e, 0x1138e, 0x11390, 0x113b5, 0x11900, 0x11906, 0x11909, 0x11909, 0x1190c, 0x11913, 0x11915,
	0x11916, 0x11918, 0x1192f, 0x11a00, 0x11a00, 0x11a0b, 0x11a32, 0x11a50, 0x11a50, 0x11a5c, 0x11a83,
	0x11f04, 0x11f10, 0x11f12, 0x11f33]

// The code points of Indic_Conjunct_Break=Linker, as ranges.
const sty_indic_linkers = [u32(0x094d), 0x094d, 0x09cd, 0x09cd, 0x0acd, 0x0acd, 0x0b4d, 0x0b4d,
	0x0c4d, 0x0c4d, 0x0d4d, 0x0d4d, 0x1039, 0x1039, 0x17d2, 0x17d2, 0x1a60, 0x1a60, 0x1b44, 0x1b44,
	0x1bab, 0x1bab, 0xa9c0, 0xa9c0, 0xaaf6, 0xaaf6, 0x10a3f, 0x10a3f, 0x11133, 0x11133, 0x113d0,
	0x113d0, 0x1193e, 0x1193e, 0x11a47, 0x11a47, 0x11a99, 0x11a99, 0x11f42, 0x11f42]

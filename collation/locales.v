module collation

import sync

// The choice of the locale of `a.localeCompare(b, locales)` and `Intl.Collator(locales)`, ported from V8
// (Intl::CanonicalizeLocaleList, Intl::ResolveLocale with its LookupMatcher) and from what it calls of ICU:
// the reading of a language tag (uloc_tag.cpp, localebuilder.cpp) and its canonical form (AliasReplacer of
// locid.cpp). The data are lines that tools/gen_collation_locales.mjs writes: the first character of each
// one says what it has.

// LocaleTag is what a tag has that the order depends on, in the canonical form.
struct LocaleTag {
mut:
	language string // empty for `und`
	script   string
	region   string
	variants []string // in lower case, sorted
	// The keywords of the extension `u`: the first one of each key, with its type (empty: `yes`).
	keywords map[string]string
	// The extensions, to know when two tags are the same one.
	rest []string
}

fn (t &LocaleTag) str() string {
	mut parts := [t.language, t.script, t.region]
	parts << t.variants
	parts << t.rest
	return parts.join('-')
}

// The languages of two letters that V8 does not take as they are.
const legacy_languages = ['in', 'iw', 'ji', 'jw', 'mo', 'sh', 'tl', 'no']

// locale_tag ports Intl::CanonicalizeLanguageTag: none for its RangeError.
fn locale_tag(text string) ?LocaleTag {
	if (text.len == 2 && text.bytes().all(it >= `a` && it <= `z`) && text !in legacy_languages)
		|| text == 'fil' {
		return LocaleTag{
			language: text
		}
	}
	if !is_ascii(text) {
		return none
	}
	parts := text.to_lower_ascii().split('-')
	if parts.any(it.len == 0 || !is_alphanumeric(it) || it.len > 8) || !is_language(parts[0]) {
		return none
	}
	mut tag := LocaleTag{
		language: if parts[0] == 'und' { '' } else { parts[0] }
	}
	mut i := 1
	if i < parts.len && is_script(parts[i]) {
		tag.script = parts[i].capitalize()
		i++
	}
	if i < parts.len && is_region(parts[i]) {
		tag.region = parts[i].to_upper_ascii()
		i++
	}
	i = tag.read_variants(parts, i)?
	mut singletons := []string{}
	mut keywords := []string{}
	for i < parts.len {
		singleton := parts[i]
		i++
		start := i
		if singleton == 'x' {
			// The rest is of private use, but for what follows ICU's own `lvariant`.
			for i < parts.len && parts[i] != 'lvariant' {
				i++
			}
			if i < parts.len {
				end := i + 1
				i = tag.read_variants(parts, end)?
				if i == end || i < parts.len {
					return none
				}
			} else if i == start {
				return none
			} else {
				tag.rest << 'x-' + parts[start..].join('-')
			}
			break
		}
		if singleton.len != 1 || singleton in singletons {
			return none
		}
		singletons << singleton
		for i < parts.len && parts[i].len > 1 {
			i++
		}
		if i == start {
			return none
		}
		values := parts[start..i]
		match singleton {
			'u' { keywords = values.clone() }
			't' { check_transform(values)? }
			else {}
		}
		if singleton != 'u' {
			tag.rest << '${singleton}-${values.join('-')}'
		}
	}
	// After the variants, those of `x-lvariant` too: `va-posix` is one when there are no others.
	tag.read_keywords(keywords)?
	tag.replace_aliases()
	tag.variants.sort()
	tag.rest.sort()
	return tag
}

// read_variants reads the variants from a place on, and gives where they end; none when one is repeated.
fn (mut t LocaleTag) read_variants(parts []string, start int) ?int {
	mut i := start
	for i < parts.len && is_variant(parts[i]) {
		if parts[i] in t.variants {
			return none
		}
		t.variants << parts[i]
		i++
	}
	return i
}

// read_keywords reads the extension `u`: attributes, then keys with their types.
fn (mut t LocaleTag) read_keywords(values []string) ? {
	mut attributes := []string{}
	mut keys := []string{}
	mut types := [][]string{}
	for value in values {
		if value.len == 2 && value[1].is_letter() {
			keys << value
			types << []string{}
		} else if keys.len > 0 {
			types[types.len - 1] << value
		} else if value.len < 3 {
			return none
		} else {
			attributes << value
		}
	}
	// The variant POSIX has a key of its own, which is not one when there are other variants.
	has_variants := t.variants.len > 0
	mut seen := []string{}
	for k, name in keys {
		value := types[k].join('-')
		if name == 'va' && value == 'posix' && !has_variants {
			t.variants = ['posix']
			continue
		}
		// Only the first one of a key counts, and the types of the others are not checked.
		if name in seen {
			continue
		}
		seen << name
		if types[k].any(it.len < 3) {
			return none
		}
		t.keywords[name] = value
		t.rest << 'u-${name}-${if value == 'true' { '' } else { value }}'
	}
	attributes.sort()
	mut previous := ''
	for attribute in attributes {
		if attribute != previous {
			t.rest << 'u-${attribute}'
		}
		previous = attribute
	}
}

// check_transform checks the extension `t`: a language tag, then keys with their values.
fn check_transform(values []string) ? {
	mut i := 0
	if is_language(values[0]) {
		i++
		if i < values.len && is_script(values[i]) {
			i++
		}
		if i < values.len && is_region(values[i]) {
			i++
		}
		mut tag := LocaleTag{}
		i = tag.read_variants(values, i)?
	}
	for i < values.len {
		if values[i].len != 2 || !values[i][0].is_letter() || !values[i][1].is_digit() {
			return none
		}
		i++
		start := i
		for i < values.len && values[i].len > 2 {
			i++
		}
		if i == start {
			return none
		}
	}
}

fn is_alphanumeric(s string) bool {
	return s.bytes().all(it.is_alnum())
}

fn is_word(s string) bool {
	return s.bytes().all(it.is_letter())
}

fn is_language(s string) bool {
	return s.len >= 2 && s.len != 4 && is_word(s)
}

fn is_script(s string) bool {
	return s.len == 4 && is_word(s)
}

fn is_region(s string) bool {
	return (s.len == 2 && is_word(s)) || (s.len == 3 && s.bytes().all(it.is_digit()))
}

fn is_variant(s string) bool {
	return s.len >= 5 || (s.len == 4 && s[0].is_digit())
}

// --- The canonical form (AliasReplacer). ---

fn (mut t LocaleTag) replace_aliases() {
	data := locales()
	t.variants.sort()
	for t.replace_language(data, true, true, true) || t.replace_language(data, true, true, false)
		|| t.replace_language(data, true, false, true)
		|| t.replace_language(data, true, false, false)
		|| t.replace_language(data, false, false, true) || t.replace_region(data)
		|| t.replace_script(data) || t.replace_variant(data) {
	}
}

fn (mut t LocaleTag) replace_language(data &Locales, with_language bool, with_region bool, with_variants bool) bool {
	if (with_region && t.region == '') || (with_variants && t.variants.len == 0) {
		return false
	}
	for k in 0 .. if with_variants { t.variants.len } else { 1 } {
		mut key := if with_language { t.language } else { 'und' }
		if with_region {
			key += '_' + t.region
		}
		variant := if with_variants { t.variants[k] } else { '' }
		if with_variants {
			key += '_' + variant
		}
		replacement := data.language_aliases[key] or { continue }
		mut parts := replacement.split('_')
		language := if parts[0] == 'und' { t.language } else { parts[0] }
		parts.delete(0)
		mut script := t.script
		if parts.len > 0 && parts[0].len == 4 && parts[0][0].is_letter() {
			if script == '' {
				script = parts[0]
			}
			parts.delete(0)
		}
		mut region := if with_region { '' } else { t.region }
		if parts.len > 0 && parts[0].len in [2, 3] {
			region = if t.region == '' { parts[0] } else { t.region }
			parts.delete(0)
		}
		mut new_variant := ''
		if parts.len > 0 && parts[0].len >= 4 {
			new_variant = if with_variants { variant } else { parts[0] }
		}
		if language == t.language && script == t.script && region == t.region
			&& new_variant == variant {
			continue
		}
		t.language = language
		t.script = script
		t.region = region
		if with_variants {
			if new_variant == '' {
				t.variants.delete(k)
			} else {
				t.variants[k] = new_variant
			}
		}
		return true
	}
	return false
}

fn (mut t LocaleTag) replace_region(data &Locales) bool {
	replacement := data.region_aliases[t.region] or { return false }
	regions := replacement.split(',')
	mut region := regions[0]
	if regions.len > 1 {
		// Of several ones, the likely one of the language with its script.
		language := if t.language == '' { 'und' } else { t.language }
		likely := data.likely_regions['${language}-${t.script}'] or {
			data.likely_regions[language] or { '' }
		}
		if likely in regions {
			region = likely
		}
	}
	t.region = region
	return true
}

fn (mut t LocaleTag) replace_script(data &Locales) bool {
	t.script = data.script_aliases[t.script] or { return false }
	return true
}

fn (mut t LocaleTag) replace_variant(data &Locales) bool {
	for k, variant in t.variants {
		replacement := data.variant_aliases[variant] or { continue }
		t.variants[k] = replacement
		if variant == 'heploc' {
			t.variants = t.variants.filter(it != 'hepburn')
		}
		return true
	}
	return false
}

// --- The data. ---

struct Locales {
mut:
	// The locales that Intl.Collator has, with the place in `types` of what each one has: the number of the
	// tailoring of each type (`standard` and those of `co`).
	available map[string]int
	types     []map[string]int
	// The likely regions that choose one of the several that some region is now.
	likely_regions map[string]string
	// The aliases of the canonical form.
	language_aliases map[string]string
	script_aliases   map[string]string
	region_aliases   map[string]string
	variant_aliases  map[string]string
}

const locales_value = &Locales{}
const locales_once = sync.new_once()

fn locales() &Locales {
	mut once := locales_once
	once.do(load_locales)
	return locales_value
}

fn load_locales() {
	unsafe {
		mut data := locales_value
		data.load()
	}
}

fn (mut d Locales) load() {
	for line in unpack(locales_data, locales_size).bytestr().split('\n') {
		f := line.split(' ')
		match f[0] {
			'S' {
				mut types := map[string]int{}
				for entry in f[1].split(',') {
					name, number := entry.split_once(':') or { continue }
					types[name] = number.int()
				}
				for name in f[2..] {
					d.available[name] = d.types.len
				}
				d.types << types.move()
			}
			'l' {
				for name in f[2..] {
					d.likely_regions[name] = f[1]
				}
			}
			'L' {
				d.language_aliases[f[1]] = f[2]
			}
			'C' {
				d.script_aliases[f[1]] = f[2]
			}
			'R' {
				d.region_aliases[f[1]] = f[2]
			}
			'V' {
				d.variant_aliases[f[1]] = f[2]
			}
			else {}
		}
	}
}

// --- The collator. ---

// ResolvedLocale is what the order depends on.
struct ResolvedLocale {
	locale     string = 'en-US' // the available one: `en-US-posix` with the variant POSIX
	collation  string = 'standard'
	tailoring  int
	numeric    bool
	case_first string
}

// resolve ports Intl::ResolveLocale for the collations: the first tag that is an available locale, or is one
// without its last parts.
fn resolve(tags []LocaleTag) ResolvedLocale {
	d := locales()
	for tag in tags {
		// BestAvailableLocale. A tag with other extensions gets to the one without them.
		mut parts := [tag.language, tag.script, tag.region].filter(it != '')
		if tag.variants != ['posix'] {
			parts << tag.variants
		}
		for parts.len > 0 && parts.join('-') !in d.available {
			parts.delete_last()
		}
		// `und`, which is none, may have a script and a region.
		if parts.len == 0 || tag.language == '' {
			continue
		}
		mut name := parts.join('-')
		// The variant POSIX is a key of the extension, which comes after what was found.
		if name == 'en-US' && (tag.variants == ['posix'] || (tag.keywords['va'] or { '' }) == 'posix') {
			name = 'en-US-posix'
		}
		types := d.types[d.available[name]].clone()
		mut kind := tag.keywords['co'] or { 'standard' }
		if kind !in types || kind == 'search' {
			kind = 'standard'
		}
		kn := tag.keywords['kn'] or { 'false' }
		kf := tag.keywords['kf'] or { '' }
		return ResolvedLocale{
			locale:     name
			collation:  kind
			tailoring:  types[kind]
			numeric:    kn in ['', 'true', 'yes']
			case_first: match kf {
				'no' { 'false' }
				'upper', 'lower', 'false' { kf }
				else { '' }
			}
		}
	}
	// The default locale, en-US.
	return ResolvedLocale{}
}

// locale_error is the message of the RangeError V8 throws for a text that is not a language tag, as the V8 of
// Node 24 writes it: another one when the text does not start with a language, a script and a region
// (JSLocale::StartsWithUnicodeLanguageId).
fn locale_error(text string) string {
	mut parts := text.split('-')
	if parts.last() == '' {
		parts.delete_last()
	}
	if parts.len == 0 || !is_language(parts[0]) || parts[0].len > 8 {
		return 'Incorrect locale information provided'
	}
	mut i := 1
	if i < parts.len && is_script(parts[i]) {
		i++
	}
	if i < parts.len && is_region(parts[i]) {
		i++
	}
	for i < parts.len && !(parts[i].len == 1 && is_alphanumeric(parts[i])) {
		if parts[i].len > 8 || !is_alphanumeric(parts[i]) || !is_variant(parts[i]) {
			return 'Incorrect locale information provided'
		}
		i++
	}
	if !is_ascii(text) {
		// V8 reads the bytes of its UTF-8 as characters.
		return 'Invalid language tag: ' + text.bytes().map(rune(it)).string()
	}
	return 'Invalid language tag: ' + text.to_lower_ascii()
}

// is_language_tag tells whether `Intl.getCanonicalLocales(text)` takes a text.
pub fn is_language_tag(text string) bool {
	_ := locale_tag(text) or { return false }
	return true
}

// CollatorCache is the collators that were asked for, by their locales.
struct CollatorCache {
mut:
	mutex     &sync.Mutex = sync.new_mutex()
	collators map[string]&Collator
}

const collator_cache = &CollatorCache{}

const root_collator = &Collator{
	is_root: true
}

// new_collator is `Intl.Collator(locales)`, with its default options: the one of `a.localeCompare(b, locales)`.
// Its range_error is not empty when a locale is not a language tag.
pub fn new_collator(locales []string) &Collator {
	if locales.len == 0 || (locales.len == 1 && locales[0] == 'en-US') {
		return root_collator
	}
	key := locales.join('\n')
	mut cache := unsafe { collator_cache }
	cache.mutex.lock()
	found := cache.collators[key] or { unsafe { nil } }
	cache.mutex.unlock()
	if !isnil(found) {
		return found
	}
	collator := make_collator(locales)
	cache.mutex.lock()
	unsafe {
		cache.collators[key] = collator
	}
	cache.mutex.unlock()
	return collator
}

fn make_collator(locales []string) &Collator {
	mut tags := []LocaleTag{cap: locales.len}
	mut seen := []string{}
	for text in locales {
		tag := locale_tag(text) or {
			return &Collator{
				range_error: locale_error(text)
			}
		}
		if tag.str() !in seen {
			seen << tag.str()
			tags << tag
		}
	}
	resolved := resolve(tags)
	own := if resolved.tailoring > 0 { tailoring(resolved.tailoring) } else { unsafe { nil } }
	options := if isnil(own) { u32(0) } else { own.options }
	case_first := match resolved.case_first {
		'upper' { CaseFirst.upper }
		'lower' { CaseFirst.lower }
		'false' { CaseFirst.off }
		else {
			if options & 0x300 == 0x300 { CaseFirst.upper } else { CaseFirst.off }
		}
	}
	if isnil(own) && !resolved.numeric && case_first == .off {
		return root_collator
	}
	shifted := options & 0xc != 0
	mut latin := if isnil(own) { tables().root.latin } else { own.latin }
	if resolved.numeric {
		latin = latin.clone()
		for digit in 0 .. 10 {
			latin[0x30 + digit] = max_u64
		}
	}
	return &Collator{
		tailoring:          own
		numeric:            resolved.numeric
		case_first:         case_first
		backward_secondary: options & 0x800 != 0
		shifted:            shifted
		plain_ascii:        (isnil(own) || own.plain_ascii) && !resolved.numeric && !shifted
			&& case_first == .off
		latin:              latin
	}
}

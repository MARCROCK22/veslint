module collation

import sync

// The choice of the locale of `a.localeCompare(b, locales)` and `Intl.Collator(locales)`, ported from V8
// (Intl::CanonicalizeLocaleList, Intl::ResolveLocale) and from what it calls of ICU: the reading of a
// language tag (uloc_tag.cpp, localebuilder.cpp), its canonical form (AliasReplacer of locid.cpp), and
// icu::LocaleMatcher (localematcher.cpp, loclikelysubtags.cpp, locdistance.cpp), which takes the first
// tag that is near enough to a locale that has an order. The data are lines of ICU's structures
// (tools/collation_dump.cpp writes them, tools/gen_collation_locales.mjs chooses the ones here): the
// first character of each one says what it has.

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
	if parts.any(!is_alphanumeric(it) || it.len > 8) || !is_language(parts[0]) {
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
			'u' { tag.read_keywords(values)? }
			't' { check_transform(values)? }
			else {}
		}
		if singleton != 'u' {
			tag.rest << '${singleton}-${values.join('-')}'
		}
	}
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
	mut types := map[string][]string{}
	mut key := ''
	for value in values {
		if value.len == 2 && value[1].is_letter() {
			key = value
			// Only the first one of a key counts.
			if key in keys {
				key = '-'
			} else {
				keys << key
			}
		} else if value.len < 3 {
			return none
		} else if key == '' {
			attributes << value
		} else {
			types[key] << value
		}
	}
	for name in keys {
		value := types[name] or { []string{} }.join('-')
		// The variant POSIX has a key of its own, which is not one when there are other variants.
		if name == 'va' && value == 'posix' && t.variants.len == 0 {
			t.variants << 'posix'
			continue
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
		// Of several ones, the likely one of the language, where the data have the language.
		_, _, known := data.likely_language(t.language)
		likely := data.maximize(t.language, t.script, '').region
		if known && likely in regions {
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

// Lsr is a language with its script and its region, and which of them were written.
struct Lsr {
	language string
	script   string
	region   string
	flags    int = explicit_lsr
}

const explicit_region = 1
const explicit_script = 2
const explicit_language = 4
const explicit_lsr = 7

// Trie is one of ICU's tries of subtags: the values by the path of subtags, each one with a `/` after it, and
// the paths that go on.
struct Trie {
mut:
	values map[string]int
	inner  map[string]bool
}

fn (mut t Trie) add(path string, value int) {
	t.values[path] = value
	for i, c in path[..path.len - 1] {
		if c == `/` {
			t.inner[path[..i + 1]] = true
		}
	}
	t.inner[''] = true
}

fn (t &Trie) goes_on(path string) bool {
	return path in t.inner
}

// SupportedLocale is a locale that Intl.Collator has.
struct SupportedLocale {
	base   string // its language and its script, as in Locales.types
	region string
	lsr    Lsr
}

struct Locales {
mut:
	threshold         int
	demotion          int
	language_distance int
	script_distance   int
	region_distance   int
	min_region        int
	supported         []SupportedLocale
	// The number of the tailoring of each type (`standard` and those of `co`), by language/script and, when
	// it has others, the region.
	types map[string]map[string]int
	// Likely subtags.
	likely       Trie
	likely_lsrs  map[int]Lsr
	macroregions map[string]bool
	languages    map[string]string // the other name of a language, for the matcher
	regions      map[string]string
	// Distances.
	distances  Trie
	partitions map[string]string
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
			'M' {
				d.threshold = f[1].int()
				d.demotion = f[2].int()
			}
			'D' {
				d.language_distance = f[1].int()
				d.script_distance = f[2].int()
				d.region_distance = f[3].int()
				d.min_region = f[4].int()
			}
			'S' {
				own := f[1].split('/')
				d.supported << SupportedLocale{
					base:   '${own[0]}/${own[1]}'
					region: own[2]
					lsr:    lsr_of(f[2], f[3].int())
				}
			}
			'B' {
				mut types := map[string]int{}
				for entry in f[3..] {
					name, number := entry.split_once(':') or { continue }
					types[name] = number.int()
				}
				d.types[if f[2] == '-' { f[1] } else { '${f[1]} ${f[2]}' }] = types.move()
			}
			'K' {
				d.likely.add(f[1], f[2].int())
			}
			'X' {
				d.likely_lsrs[f[1].int()] = lsr_of(f[2], explicit_lsr)
			}
			'a' {
				d.languages[f[1]] = f[2]
			}
			'r' {
				d.regions[f[1]] = f[2]
			}
			'm' {
				d.macroregions[f[1]] = true
			}
			'd' {
				d.distances.add(f[1], f[2].int())
			}
			'P' {
				d.partitions[f[1]] = f[2]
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

fn lsr_of(text string, flags int) Lsr {
	parts := text.split('/')
	return Lsr{
		language: parts[0]
		script:   parts[1]
		region:   parts[2]
		flags:    flags
	}
}

// --- Likely subtags (loclikelysubtags.cpp). ---

// The value of a language whose script says nothing more.
const skip_script = 1

// likely_next is the value of a path with one more subtag: 0 when it goes on, -1 when there is none.
fn (d &Locales) likely_next(path string, subtag string) (int, string) {
	next := path + if subtag == '' { '*' } else { subtag } + '/'
	if value := d.likely.values[next] {
		return value, next
	}
	return if d.likely.goes_on(next) { 0 } else { -1 }, next
}

// likely_language and likely_script are the steps of LikelySubtags::maximize for the language and the script:
// the value, the path, and whether the subtag is one the data have.
fn (d &Locales) likely_language(language string) (int, string, bool) {
	value, path := d.likely_next('', language)
	if value < 0 {
		return value, '*/', false
	}
	return value, path, true
}

fn (d &Locales) likely_script(before int, start string, known bool, script string) (int, string, bool) {
	if before > 0 {
		return if before == skip_script { 0 } else { before }, start, known
	}
	value, path := d.likely_next(start, script)
	if value >= 0 {
		return value, path, true
	}
	if !known {
		return value, '*/*/', false
	}
	other, other_path := d.likely_next(start, '')
	return other, other_path, true
}

// maximize ports LikelySubtags::maximize.
fn (d &Locales) maximize(own_language string, own_script string, own_region string) Lsr {
	language := if own_language == 'und' { '' } else { own_language }
	script := if own_script == 'Zzzz' { '' } else { own_script }
	region := if own_region == 'ZZ' { '' } else { own_region }
	if language != '' && script != '' && region != '' {
		return Lsr{
			language: language
			script:   script
			region:   region
		}
	}
	mut keeps_region := false
	first, first_path, language_known := d.likely_language(language)
	mut keeps_language := if language_known { language != '' } else { true }
	// The script is kept too where it is not in the data.
	mut keeps_script := script != ''
	if first <= 0 {
		after, _ := d.likely_next(first_path, script)
		if after < 0 {
			keeps_script = true
		}
	}
	mut value, path, known := d.likely_script(first, first_path, language_known, script)
	if value > 0 {
		keeps_region = region != ''
	} else {
		value, _ = d.likely_next(path, region)
		if value >= 0 {
			if region != '' && region !in d.macroregions {
				keeps_region = true
			}
		} else {
			keeps_region = true
			if !known {
				value = d.likely.values['*/*/*/'] or { 0 }
			} else {
				value, _ = d.likely_next(path, '')
				if value < 0 {
					keeps_language = language != ''
					keeps_script = script != ''
					keeps_region = region != ''
					value, _ = d.likely_next('*/*/', region)
					if value < 0 {
						value, _ = d.likely_next('*/*/', '')
					}
				}
			}
		}
	}
	likely := d.likely_lsrs[value] or { Lsr{} }
	return Lsr{
		language: if keeps_language { if language == '' { 'und' } else { language } } else { likely.language }
		script:   if keeps_script { script } else { likely.script }
		region:   if keeps_region { region } else { likely.region }
		flags:    (if keeps_language { explicit_language } else { 0 }) | (if keeps_script {
			explicit_script
		} else {
			0
		}) | (if keeps_region { explicit_region } else { 0 })
	}
}

// likely_index ports LikelySubtags::getLikelyIndex: the likely subtags of a language with a script.
fn (d &Locales) likely_of(language string, script string) Lsr {
	first, first_path, language_known := d.likely_language(language)
	mut value, path, _ := d.likely_script(first, first_path, language_known, script)
	if value <= 0 {
		value, _ = d.likely_next(path, '')
	}
	return d.likely_lsrs[value] or { Lsr{} }
}

// maximized ports getMaximalLsrOrUnd of localematcher.cpp and LikelySubtags::makeMaximizedLsrFrom.
fn (d &Locales) maximized(t &LocaleTag) Lsr {
	if t.language == '' && t.script == '' && t.region == '' && t.variants.len == 0
		&& t.rest.len == 0 {
		return Lsr{
			language: 'und'
		}
	}
	// The pseudolocales match only themselves.
	if t.region in ['XA', 'XB', 'XC']
		|| (t.variants.len == 1 && t.variants[0] in ['psaccent', 'psbidi', 'pscrack']) {
		return Lsr{
			language: "'${t.language}"
		}
	}
	return d.maximize(d.languages[t.language] or { t.language }, t.script, d.regions[t.region] or {
		t.region
	})
}

// --- Distances (locdistance.cpp). ---

// The distances have three bits more, for what is less than one.
const distance_shift = 3

const distance_skip_script = 0x80

// best_match ports LocaleDistance::getBestIndexAndDistance: the nearest supported locale, or -1, and its
// distance, below the threshold.
fn (d &Locales) best_match(desired Lsr, shifted_threshold int) (int, int) {
	mut threshold := shifted_threshold
	mut best := -1
	desired_path := desired.language + '/'
	has_language := d.distances.goes_on(desired_path)
	for k, supported in d.supported {
		mut path := desired_path + supported.lsr.language + '/'
		mut star := true
		mut distance := if desired.language == supported.lsr.language { 0 } else { d.language_distance }
		mut skips_script := false
		mut last := false
		if has_language {
			if value := d.distances.values[path] {
				star = false
				distance = value & ~distance_skip_script
				skips_script = value & distance_skip_script != 0
				last = !d.distances.goes_on(path)
			}
		}
		rounded := (threshold + 7) >> distance_shift
		if distance > rounded {
			continue
		}
		if star || skips_script || last {
			if desired.script != supported.lsr.script {
				distance += d.script_distance
			}
		} else {
			mut next := '${path}${desired.script}/${supported.lsr.script}/'
			if value := d.distances.values[next] {
				distance += value
			} else {
				next = path + '*/'
				if desired.script != supported.lsr.script {
					distance += d.distances.values[next] or { 0 }
				}
			}
			path = next
			last = !d.distances.goes_on(path)
		}
		if distance > rounded {
			continue
		}
		if desired.region != supported.lsr.region {
			if star || last {
				distance += d.region_distance
			} else {
				if d.min_region > rounded - distance {
					continue
				}
				distance += d.partitions_distance(path, desired.region, supported.lsr.region,
					rounded - distance)
			}
		}
		mut shifted := distance << distance_shift
		if shifted == 0 {
			// Between equivalent locales, the one that was written alike.
			shifted = desired.flags ^ supported.lsr.flags
			if shifted < threshold {
				if shifted == 0 {
					return k, 0
				}
				best = k
				threshold = shifted
			}
		} else if shifted < threshold {
			best = k
			threshold = shifted
		} else if shifted == threshold && best >= 0
			&& d.is_likelier(supported.lsr, d.supported[best].lsr) {
			best = k
		}
	}
	return best, threshold
}

// partitions_distance ports LocaleDistance::getRegionPartitionsDistance: the highest distance between the
// partitions of the regions.
fn (d &Locales) partitions_distance(path string, desired string, supported string, threshold int) int {
	fallback := d.distances.values[path + '*/'] or { 0 }
	mut distance := 0
	for a in d.partitions[desired] or { '.' } {
		for b in d.partitions[supported] or { '.' } {
			value := d.distances.values['${path}${a.ascii_str()}/${b.ascii_str()}/'] or { fallback }
			if value > threshold {
				return value
			}
			if value > distance {
				distance = value
			}
		}
	}
	return distance
}

// is_likelier ports LikelySubtags::compareLikely: `a` has more of the likely subtags than `b`.
fn (d &Locales) is_likelier(a Lsr, b Lsr) bool {
	if a.language != b.language {
		return false
	}
	if a.script != b.script {
		return a.script == d.likely_of(a.language, '').script
	}
	if a.region != b.region {
		// ICU gives the region in the place of the script: the script does not count.
		return a.region == d.likely_of(a.language, a.region).region
	}
	return false
}

// --- The collator. ---

// ResolvedLocale is what the order depends on.
struct ResolvedLocale {
	locale     string = 'en-US' // without its variants and its extensions
	collation  string = 'standard'
	tailoring  int
	numeric    bool
	case_first string
}

// resolve ports Intl::ResolveLocale for the collations.
fn resolve(tags []LocaleTag) ResolvedLocale {
	d := locales()
	mut threshold := d.threshold << distance_shift
	mut best := -1
	mut chosen := LocaleTag{}
	for tag in tags {
		// LocaleMatcher::getBestSuppIndex.
		lsr := d.maximized(tag)
		mut exact := -1
		for k, supported in d.supported {
			if supported.lsr == lsr {
				exact = k
				break
			}
		}
		if exact >= 0 {
			best = exact
			chosen = tag
			break
		}
		found, distance := d.best_match(lsr, threshold)
		if found >= 0 {
			best = found
			chosen = tag
			threshold = distance
		}
		threshold -= d.demotion << distance_shift
		if threshold <= 0 {
			break
		}
	}
	if best < 0 {
		// The default locale, en-US.
		return ResolvedLocale{}
	}
	// LocaleMatcher::Result::makeResolvedLocale.
	base := d.supported[best].base
	region := if chosen.region == '' { d.supported[best].region } else { chosen.region }
	key := if chosen.variants.len > 0 && chosen.variants[0] == 'posix' {
		'${base} ${region}/POSIX'
	} else {
		'${base} ${region}'
	}
	// The types of the first one of these that has its own.
	mut place := base
	if key in d.types {
		place = key
	} else if '${base} ${region}' in d.types {
		place = '${base} ${region}'
	}
	types := d.types[place].clone()
	mut name := chosen.keywords['co'] or { 'standard' }
	if name !in types || name == 'search' {
		name = 'standard'
	}
	kn := chosen.keywords['kn'] or { 'false' }
	kf := chosen.keywords['kf'] or { '' }
	return ResolvedLocale{
		locale:     [base.replace('/', '-').trim_right('-'), region].filter(it != '').join('-')
		collation:  name
		tailoring:  types[name]
		numeric:    kn in ['', 'true', 'yes']
		case_first: match kf {
			'no' { 'false' }
			'upper', 'lower', 'false' { kf }
			else { '' }
		}
	}
}

// locale_error is the message of the RangeError V8 throws for a locale that is not a language tag.
pub const locale_error = 'Incorrect locale information provided'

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
// It fails with locale_error for one that is not a language tag.
pub fn new_collator(locales []string) !&Collator {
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
	collator := make_collator(locales)!
	cache.mutex.lock()
	unsafe {
		cache.collators[key] = collator
	}
	cache.mutex.unlock()
	return collator
}

fn make_collator(locales []string) !&Collator {
	mut tags := []LocaleTag{cap: locales.len}
	mut seen := []string{}
	for text in locales {
		tag := locale_tag(text) or { return error(locale_error) }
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
		else { if options & 0x300 == 0x300 { CaseFirst.upper } else { CaseFirst.off } }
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

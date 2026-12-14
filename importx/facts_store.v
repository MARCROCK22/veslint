module importx

import hash
import offsets
import os
import sync

// ParserKind is what parses the modules of a file extension: the parser of the configuration, or the
// one `import-x/parsers` or `import-x/parsers-next` gives.
pub enum ParserKind as u8 {
	typescript // typescript-eslint's parser
	vue        // vue-eslint-parser
	svelte     // svelte-eslint-parser
	other      // one veslint does not have: code TypeScript's parser rejects tells nothing
}

// ParseRequest is a module to be parsed.
pub struct ParseRequest {
pub:
	path   string
	src    string
	parser ParserKind
	jsx    bool // parserOptions.ecmaFeatures.jsx, for the extensions TypeScript does not know
	// no_parse: the parser has no `parse`, whose error is the one the plugin tells.
	no_parse bool
	// interop: `esModuleInterop` of the tsconfig.
	interop bool
	marked  bool // the text mentions a deprecation: the comments of the exports are kept
}

// ParseModule ports analyzeAstModule: the facts of a module, nil when it is not one.
pub type ParseModule = fn (request ParseRequest) &ModuleFacts

// FactsStore has the facts of the modules a run read, for all its threads: each one is read and
// parsed once, by the first that asks for it, while the others wait. Reading a module asks for no
// other one, so that no thread waits for itself.
@[heap]
pub struct FactsStore {
	parse ParseModule = unsafe { nil }
mut:
	mutex     &sync.Mutex = sync.new_mutex()
	entries   map[string]&FactsEntry
	originals map[string]string
	count     int
	round     int // how many times it forgot
	// What no-unused-modules knows of the project (usage.v).
	linted []LintedFile
	usages map[string]&UsageEntry
}

@[heap]
struct FactsEntry {
mut:
	mutex &sync.Mutex = sync.new_mutex()
	ready bool
	facts &ModuleFacts = unsafe { nil }
	// The text the facts are of, and the round it was read in.
	length int
	sum    u64
	round  int
}

pub fn new_facts_store(parse ParseModule) &FactsStore {
	return &FactsStore{
		parse: parse
	}
}

// forget is called between the requests of a server, for it to see the changes of the files: the text of
// each module is read again, and the facts of one that did not change are kept.
pub fn (mut s FactsStore) forget() {
	s.mutex.lock()
	s.round++
	s.originals = map[string]string{}
	s.usages = map[string]&UsageEntry{}
	s.mutex.unlock()
}

// keep is called before `--fix` writes a file: the other files are linted with its first text, as
// ESLint writes the files when all are linted.
pub fn (mut s FactsStore) keep(path string, text string) {
	s.mutex.lock()
	if path !in s.originals {
		s.originals[path] = text
	}
	s.mutex.unlock()
}

// parsed is how many times a module was parsed or lexed.
pub fn (mut s FactsStore) parsed() int {
	s.mutex.lock()
	count := s.count
	s.mutex.unlock()
	return count
}

fn (mut s FactsStore) entry(key string) &FactsEntry {
	s.mutex.lock()
	defer {
		s.mutex.unlock()
	}
	if known := s.entries[key] {
		return known
	}
	made := &FactsEntry{}
	s.entries[key] = made
	return made
}

fn (mut s FactsStore) text(path string) ?string {
	s.mutex.lock()
	original := s.originals[path] or { '' }
	kept := original != '' || path in s.originals
	s.mutex.unlock()
	raw := if kept { original } else { os.read_file(path) or { return none } }
	decoded, _ := offsets.decode_utf8(raw)
	src, _ := offsets.strip_bom(decoded)
	return src
}

// ModuleReading is how the modules of a ModuleGraph are read.
struct ModuleReading {
	jsx      bool
	interop  bool
	tomdoc   bool
	no_parse bool
}

// facts ports the part of ModuleInfo.for, and of astAnalysis with `parsed`, that only depends on the
// text of the module: nil for what is not a module.
fn (mut s FactsStore) facts(path string, parser ParserKind, alternate bool, parsed bool, reading ModuleReading) &ModuleFacts {
	key := '${path}\0${int(parser)}${int(alternate)}${int(parsed)}${int(reading.jsx)}${int(reading.interop)}${int(reading.tomdoc)}${int(reading.no_parse)}'
	mut entry := s.entry(key)
	entry.mutex.lock()
	defer {
		entry.mutex.unlock()
	}
	if entry.ready && entry.round == s.round {
		return entry.facts
	}
	src := s.text(path) or {
		entry.facts = unsafe { nil }
		entry.length = -1
		entry.ready = true
		entry.round = s.round
		return entry.facts
	}
	sum := hash.sum64_string(src, 0)
	if !entry.ready || entry.length != src.len || entry.sum != sum {
		entry.facts = s.read(path, src, parser, alternate, parsed, reading)
		entry.length = src.len
		entry.sum = sum
		entry.ready = true
	}
	entry.round = s.round
	return entry.facts
}

fn (mut s FactsStore) read(path string, src string, parser ParserKind, alternate bool, parsed bool, reading ModuleReading) &ModuleFacts {
	nothing := unsafe { &ModuleFacts(nil) }
	s.mutex.lock()
	s.count++
	s.mutex.unlock()
	marked := src.contains('@deprecated') || (reading.tomdoc && src.contains('Deprecated:'))
	if !parsed {
		if !alternate && is_lexable(path) {
			kind, found := lex_module(src, marked)
			if kind == .found {
				return found
			}
			if kind == .script {
				return nothing
			}
		}
		if !is_maybe_module(src) {
			return nothing
		}
	}
	return s.parse(ParseRequest{
		path:     path
		src:      src
		parser:   parser
		no_parse: (reading.no_parse && !alternate) || parser == .svelte
		jsx:      reading.jsx
		interop:  reading.interop
		marked:   marked
	})
}

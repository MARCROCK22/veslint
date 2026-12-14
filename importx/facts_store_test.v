module importx

import os

fn parse_names(request ParseRequest) &ModuleFacts {
	return new_facts(ModuleFacts{
		own_exports: request.src.fields().filter(it.starts_with('$')).map(OwnExport{
			name: it[1..]
		})
	})
}

fn names_of(mut store FactsStore, path string) []string {
	facts := store.facts(path, .typescript, false, true, ModuleReading{})
	if facts == unsafe { nil } {
		return ['nothing']
	}
	return facts.own_exports.map(it.name)
}

// A module is parsed once, and again after `forget` only when its text changed.
fn test_parsed_once() {
	dir := os.join_path(os.vtmp_dir(), 'veslint_facts_store_${os.getpid()}')
	os.mkdir_all(dir)!
	defer {
		os.rmdir_all(dir) or {}
	}
	file := os.join_path(dir, 'a.ts')
	os.write_file(file, 'export \$a')!
	mut store := new_facts_store(parse_names)
	assert names_of(mut store, file) == ['a']
	assert names_of(mut store, file) == ['a']
	assert store.parsed() == 1
	// Not before it forgets: a run reads each file once.
	os.write_file(file, 'export \$b')!
	assert names_of(mut store, file) == ['a']
	store.forget()
	assert names_of(mut store, file) == ['b']
	assert store.parsed() == 2
	store.forget()
	assert names_of(mut store, file) == ['b']
	assert store.parsed() == 2
	os.rm(file)!
	assert names_of(mut store, file) == ['b']
	store.forget()
	assert names_of(mut store, file) == ['nothing']
	os.write_file(file, 'export \$b')!
	store.forget()
	assert names_of(mut store, file) == ['b']
	// The text a fix replaced is the one the others are linted with.
	store.forget()
	store.keep(file, 'export \$c')
	assert names_of(mut store, file) == ['c']
}

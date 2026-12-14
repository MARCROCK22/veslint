module importx

import json2

// enhanced_options reads the options of ResolverFactory (NapiResolveOptions) written in a setting.
fn enhanced_options(values map[string]json2.Any) EnhancedOptions {
	mut o := EnhancedOptions{}
	for key, value in values {
		match key {
			'tsconfig' {
				if value is map[string]json2.Any {
					o.tsconfig = TsconfigOptions{
						config_file: text_of(value['configFile'] or { json2.Any('') })
						references:  'references' in value
							&& (value['references'] or { json2.Any('') }) !is json2.Null
					}
				}
			}
			'alias' {
				o.alias = aliases_of(value)
			}
			'aliasFields' {
				o.alias_fields = field_paths_of(value)
			}
			'conditionNames' {
				o.condition_names = texts_of(value)
			}
			'enforceExtension' {
				o.enforce_extension = match value.int() {
					1 { EnforceExtension.enabled }
					2 { EnforceExtension.disabled }
					else { EnforceExtension.automatic }
				}
			}
			'exportsFields' {
				o.exports_fields = field_paths_of(value)
			}
			'importsFields' {
				o.imports_fields = field_paths_of(value)
			}
			'extensionAlias' {
				if value is map[string]json2.Any {
					mut alias := map[string][]string{}
					for extension, others in value {
						alias[extension] = texts_of(others)
					}
					o.extension_alias = alias.move()
				}
			}
			'extensions' {
				o.extensions = texts_of(value)
			}
			'fallback' {
				o.fallback = aliases_of(value)
			}
			'fullySpecified' {
				o.fully_specified = is_true(value)
			}
			'mainFields' {
				o.main_fields = texts_of(value)
			}
			'mainFiles' {
				o.main_files = texts_of(value)
			}
			'modules' {
				o.modules = texts_of(value)
			}
			'preferRelative' {
				o.prefer_relative = is_true(value)
			}
			'preferAbsolute' {
				o.prefer_absolute = is_true(value)
			}
			'restrictions' {
				if value is []json2.Any {
					for item in value {
						if item is map[string]json2.Any {
							o.restrictions << Restriction{
								path: text_of(item['path'] or { json2.Any('') })
							}
						}
					}
				}
			}
			'roots' {
				o.roots = texts_of(value)
			}
			'symlinks' {
				o.symlinks = is_true(value)
			}
			'nodePath' {
				o.node_path = is_true(value)
			}
			'builtinModules' {
				o.builtin_modules = is_true(value)
			}
			'allowPackageExportsInDirectoryResolve' {
				o.directory_exports = is_true(value)
			}
			else {}
		}
	}
	return o
}

// is_true tells whether a value is `true`.
fn is_true(value json2.Any) bool {
	return value is bool && value as bool
}

// aliases_of reads `alias` and `fallback`.
fn aliases_of(value json2.Any) []Alias {
	mut out := []Alias{}
	if value is map[string]json2.Any {
		for key, targets in value {
			mut values := []?string{}
			if targets is []json2.Any {
				for target in targets {
					values << if target is string { ?string(target) } else { ?string(none) }
				}
			}
			out << Alias{
				key:    key
				values: values
			}
		}
	}
	return out
}

// field_paths_of reads the names of fields of a package: each one a name or the path of a nested one.
fn field_paths_of(value json2.Any) [][]string {
	return if value is []json2.Any { value.map(texts_of(it)) } else { [][]string{} }
}

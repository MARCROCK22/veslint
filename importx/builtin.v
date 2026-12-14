module importx

// builtin_names are the modules of node (node:module's builtinModules, Node 26) with and without `node:`.
const builtin_names = ['_http_agent', '_http_client', '_http_common', '_http_incoming', '_http_outgoing',
	'_http_server', '_tls_common', '_tls_wrap', 'assert', 'assert/strict', 'async_hooks', 'buffer',
	'child_process', 'cluster', 'console', 'constants', 'crypto', 'dgram', 'diagnostics_channel',
	'dns', 'dns/promises', 'domain', 'events', 'fs', 'fs/promises', 'http', 'http2', 'https',
	'inspector', 'inspector/promises', 'module', 'net', 'os', 'path', 'path/posix', 'path/win32',
	'perf_hooks', 'process', 'punycode', 'querystring', 'readline', 'readline/promises', 'repl',
	'stream', 'stream/consumers', 'stream/promises', 'stream/web', 'string_decoder', 'sys', 'timers',
	'timers/promises', 'tls', 'trace_events', 'tty', 'url', 'util', 'util/types', 'v8', 'vm', 'wasi',
	'worker_threads', 'zlib']

// builtin_prefixed are the ones that need their `node:`.
const builtin_prefixed = ['ffi', 'sea', 'sqlite', 'test', 'test/reporters']

// is_builtin ports isBuiltin of node:module.
pub fn is_builtin(name string) bool {
	if name.starts_with('node:') {
		return name[5..] in builtin_names || name[5..] in builtin_prefixed
	}
	return name in builtin_names
}

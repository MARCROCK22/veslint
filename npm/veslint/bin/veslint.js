#!/usr/bin/env node
// Runs the veslint binary of this platform, which npm installs with the optional dependency
// @marcrock22/veslint-<platform>-<arch> (with `-musl` on Alpine), with the same arguments, stdio and
// exit code.
'use strict';

const { spawn } = require('node:child_process');
const path = require('node:path');

const name = `@marcrock22/veslint-${process.platform}-${process.arch}`;
const exe = process.platform === 'win32' ? 'veslint.exe' : 'veslint';

function binaryOf(name) {
	try {
		return path.join(path.dirname(require.resolve(`${name}/package.json`)), exe);
	} catch {
		return undefined;
	}
}

// With glibc and with musl: package managers install the one of the system, and the ones that do not
// look at `libc`, both. The one for musl needs no library, so it runs anywhere.
let bin = binaryOf(name);
if (process.platform === 'linux') {
	const static_ = binaryOf(`${name}-musl`);
	if (static_ && (!bin || !process.report.getReport().header.glibcVersionRuntime)) {
		bin = static_;
	}
}
if (!bin) {
	console.error(`veslint: the package ${name} is not installed. veslint runs on Linux and macOS (arm64 and x64) and Windows x64; on those, install @marcrock22/veslint again without omitting its optional dependencies.`);
	process.exit(1);
}

const child = spawn(bin, process.argv.slice(2), { stdio: 'inherit' });
// A signal for this process is one for veslint too (the terminal sends Ctrl+C to both).
const signals = ['SIGINT', 'SIGTERM', 'SIGHUP'];
for (const signal of signals) {
	process.on(signal, () => child.kill(signal));
}
child.on('error', (error) => {
	console.error(`veslint: could not run ${bin}: ${error.message}`);
	process.exit(1);
});
child.on('exit', (code, signal) => {
	if (signal) {
		// End as veslint ended, by the same signal.
		for (const each of signals) {
			process.removeAllListeners(each);
		}
		process.kill(process.pid, signal);
		return;
	}
	process.exit(code ?? 1);
});

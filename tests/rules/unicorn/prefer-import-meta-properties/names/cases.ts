// unicorn/prefer-import-meta-properties (81.0.2): names in strings and templates, `process.getBuiltinModule`,
// options that change the result, and the directory of a URL, which ends with a slash.
import { 'fileURLToPath' as convert, fileURLToPath } from 'node:url';
import { default as path, win32 } from 'node:path';
import type { dirname as typeOnly } from 'node:path';
declare const process: { getBuiltinModule(id: 'node:url'): typeof import('node:url') };
export const names = [
	convert(import.meta.url),
	fileURLToPath(import.meta['url']),
	process.getBuiltinModule(`node:url`).fileURLToPath(import.meta.url),
	path[`dirname`](import.meta['filename']),
	path.dirname(fileURLToPath(new URL(import.meta.url))),
];
export const kept = [
	fileURLToPath(import.meta.url, { windows: true }),
	win32.dirname(import.meta.filename),
	path.win32.dirname(import.meta.filename),
	fileURLToPath(new URL('.', import.meta.url)) + 'assets',
	path.dirname(fileURLToPath(new URL('.', import.meta.url))),
];
export function spaces() {
	const filename = fileURLToPath(import.meta.url)as string;
	return(fileURLToPath)(import.meta.url) + filename;
}
export type { typeOnly };

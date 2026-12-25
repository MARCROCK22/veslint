// unicorn/no-magic-escape-sequences: a named constant for the numeric escapes.
declare const name: string;
declare function log(...values: unknown[]): void;
declare function tag(strings: TemplateStringsArray, ...values: unknown[]): string;
declare const loader: { require(path: string): unknown };
declare function require(path: string, other?: string): unknown;
log('a \u00A0 b \xA0\u{2060}\u200b c');
log('\\u00A0 \\\u00A0 \n \u00A0');
log("é\u00A0🦄\u00A0", '\🦄\u00A0');
log(`\u00A0${name}\u{1F984}\x41 \
\u00A0`);
log(tag`\u00A0${'\u00A0'}`);
const NBSP = '\u00A0';
const RUN = '\xA0\n\u{2060}\'';
const MIXED = 'a\u00A0';
const TEMPLATE = `\u00A0`;
const TEMPLATE_WITH = `\u00A0${name}`;
const WRAPPED = ('\u00A0' as string)!;
const AS_CONST = '\u00A0' as const;
const SATISFIES = `\u00A0` satisfies string;
let letter = '\u00A0';
var variable = '\u00A0';
const { destructured = '\u00A0' } = {} as { destructured?: string };
const [item] = ['\u00A0'];
const EMPTY = '', PLAIN = 'a';
export { NBSP, RUN, MIXED, TEMPLATE, TEMPLATE_WITH, WRAPPED, AS_CONST, SATISFIES, letter, variable, destructured, item, EMPTY, PLAIN };
export const object = { '\u00A0': '\u00A0', ['\u00A0']: 1 };
export type T1 = '\u00A0' | `\u00A0`;
export type T2 = `\u00A0${string}`;
export enum E1 { A = '\u00A0' }
export declare enum E2 { A = '\u00A0' }
declare const declared: '\u00A0';
declare class Declared { readonly a = '\u00A0'; }
declare namespace N { const a = '\u00A0'; }
declare module '\u00A0' {}
export { declared, Declared };
log(import('./\u00A0'), import(('./\u00A0')), import('./\u00A0' as string), import('./a', { with: { type: '\u006Ason' } }));
log(require('./\u00A0'), require('./\u00A0', 'a'), require('./a', '\u00A0'), loader.require('./\u00A0'));
log(new URL('./\u00A0', import.meta.url), new URL('./\u00A0', name), new URL(name, '\u00A0'), new URL('./\u00A0' as string, import.meta.url));
log(/\u00A0/, new RegExp('\u00A0'));
'use \u00A0';
export class C { a = '\u00A0'; static readonly b = '\u00A0'; '\u00A0' = 1; }
export function f(a = '\u00A0') { return a === '\u00A0' ? 'a\
\u00A0' : a; }

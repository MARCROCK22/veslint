// Generates tests/syntax_error_cases.json for tsgo/syntax_errors_test.v: the error
// @typescript-eslint/typescript-estree throws for each code below (ESLint's "Parsing error"), from the
// ones installed by tests/eval_spider_byte.sh in build/eval: TypeScript's first parse diagnostic, in
// the order its parser reports them, or else the first of typescript-estree's own checks, in the
// order it converts the tree. `message` is null for a code it takes, `pos` in UTF-16 units.
// Dev-time only: run `node tools/gen_syntax_error_cases.mjs`.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const root = path.resolve(import.meta.dirname, '..');
const modules = path.join(root, 'build/eval/spider-byte/node_modules');
const require = createRequire(path.join(modules, 'eslint/package.json'));
const { parse } = require('@typescript-eslint/typescript-estree');
const version = name => JSON.parse(fs.readFileSync(path.join(modules, name, 'package.json'), 'utf8')).version;

// Each on its own, as .ts; those of `tsx` as .tsx.
const ts = [
  // TypeScript's parser: an error reported once what follows was read comes after the errors inside.
  'let a = ;', 'f("x', 'f(a "x', 'let = 1; const', 'class A { x: }', 'if (a { b }', 'a = `${b', 'function f( { }', '1_; 0x;', 'export type = { a: 1 }', 'let é = 1; let 😀 = 2;', '/* é😀 */ let a = ;',
  // `await` as a name: in a module, TypeScript 6's parser parses again the statements it stands in
  // outside of a type, a declaration without a value or a function.
  'type await = 1; export {};', 'type a<await> = await; export {};', 'interface await {} export {};', 'interface a<await> { b: await } export {};', 'interface a { await: 1; b(await: 1): void } export {};',
  'interface a extends await {} export {};', 'enum await {} export {};', 'enum a { await } export {};', 'enum a { b = await } export {};', 'namespace await {} export {};',
  'namespace a.await {} export {};', 'namespace a { let await; } export {};', 'class await {} export {};', 'class a<await> {} export {};', 'class a extends await {} export {};',
  'class a { await; b(await) {} } export {};', 'class a { [await]; } export {};', 'function await() {} export {};', 'function a(await) {} export {};', 'function a<await>(b: await) {} export {};',
  'function a(b = await) {} export {};', 'let await; export {};', 'let a: await; export {};', 'let a: (await: 1) => 1; export {};', 'let a = b as await; export {};',
  'let a = b<await>(); export {};', 'let a = await; export {};', 'let a = { await }; export {};', 'let a = { await: 1 }; export {};', 'let a = b.await; export {};',
  'let { await: a } = b; export {};', 'let a = (await) => 1; export {};', 'let a = await => 1; export {};', 'let a = function await() {}; export {};', 'let a = class await {}; export {};',
  'declare let await: 1; export {};', 'declare function await(): 1; export {};', 'declare class await {} export {};', 'declare namespace await {} export {};',
  'declare enum await {} export {};', 'declare namespace a { let await: 1; } export {};', 'await: for (;;) {} export {};', 'for (;;) { break await; } export {};',
  'try {} catch (await) {} export {};', '@await class a {} export {};', 'type a = typeof await; export {};', 'let a: typeof await; export {};', 'let a: b.await; export {};',
  'let a: await is 1; export {};', 'abstract class a { abstract b: await } export {};', 'await; export {};', 'var await; export {};', '(await); export {};',
  'type a = 1; let await; export {};', 'type await = 1; let a = await; export {};', 'import await from "a";', 'import * as await from "a";', 'import { await } from "a";',
  'import { a as await } from "a";', 'import type await from "a";', 'import await = require("a");', 'import await = a.b; export {};', 'export { await };',
  'export { a as await };', 'export type await = 1;', 'export interface await {}', 'export class await {}', 'export function await() {}', 'export default class await {}',
  'export default function await() {}', 'export default await;', 'export type { await };', 'export = await;', 'export as namespace await;', 'export let await;',
  'export enum await {}', 'export namespace await {}', 'type await = 1;', 'interface await {}', 'let await;',
  'let a = await => await; export {};', 'let a = () => await; export {};', 'let a = (await) => await; export {};', 'let a = (b = await) => b; export {};',
  'let a = { [await]: 1 }; export {};', 'let a: { [await]: 1 }; export {};', 'type a = { [await]: 1 }; export {};', 'class a implements await {} export {};',
  'let a = { await() {} }; export {};', 'let a = b satisfies await; export {};', 'let a = <await>b; export {};', 'function a() { await; } export {};', 'function a() { let await; } export {};',
  'let a = { b() { await; } }; export {};', 'class a { b = await; } export {};', 'class a { b: await; } export {};', 'class a { [await]() {} } export {};',
  'class a { get [await]() { return 1; } } export {};', 'class a { static { let await; } } export {};', 'namespace a { await; } export {};', 'new b<await>(); export {};',
  'b<await>`a`; export {};', 'let a = b<await>; export {};', 'declare let a: await; export {};', 'let a = await as 1; export {};', 'f(await); export {};',
  'let a = { [await (b)]: 1 }; export {};', 'class a { [await (b)] = 1; } export {};', 'let a = await (b); export {};', 'let a = await [b]; export {};',
  'let a = await + b; export {};', 'await\nf(); export {};', 'let a = (await) => 1, b = await (c); export {};', 'let a: typeof await.b; export {};', 'function a(b: await, [await]: c) {} export {};',
  '@a.await class b {} export {};', 'class a extends b<await> {} export {};', 'let a = b => await; export {};', 'let a = (b) => { await; }; export {};',
  'let a = async (await) => 1; export {};', 'for (let await of a) {} export {};', 'for (await of a) {} export {};', 'for (let await = 1;;) {} export {};',
  'if (a) { let await; } export {};', 'if (await) {} export {};', 'export default (await) => 1;', 'export default { [await]: 1 };',
  // `reference` directives, which TypeScript 7.1 reads otherwise.
  '/// <reference/>', '/// <reference />', '// a\n\n  /// <Reference a="b" />\n', '/* é */ /// <reference a="b"/> c', '/// <reference a="b">', '/// <reference a types="b" />', '/// <reference\u00a0types="b"/>', '/// <reference types />', "/// <reference PATH = 'b' />", '/// <reference types="b" /> /// <reference />', '/// <reference no-default-lib="true"/>', '/// <reference no-default-lib="false"/>', '/// <reference.a b />', '/// <references />', '// <reference />', '/// <reference/>\n/// <reference />', 'let a;\n/// <reference />', '/// <reference />\nlet a = ;',
  // check-syntax-errors.ts
  'switch (a) { default: b; case 1: break; default: }', 'switch (a) { default: b; }', 'function f() { throw\n a; }', 'try {} catch (e = 1) {}', 'try {} catch ({ a = 1 }) {}', 'try {} catch (e: unknown) {}',
  'declare function f() {}', 'declare async function f();', 'declare function* f();', 'function* f();', 'function f(); function f() {}', 'declare function f(): void;',
  'let a!: number = 1;', 'let a!;', 'let { a }!: any;', 'let a!: number;', 'const a!: number;', 'declare let a!: number;', 'for (using a in b) {}', 'for (await using a in b) {}', 'using a;', 'for (using a;;) {}', 'using { a } = b;', 'await using [a] = b;', 'using a = b;', 'for (using a of b) {}',
  'declare let a = 1;', 'declare var a: number = 1;', 'declare const a = 1;', 'declare const a: number = 1;', 'let;', 'var;', '({ a?: 1 });', '({ a!: 1 });', '({ async a });', '({ a? });', '({ a! });', '({ a = 1 });', '({ a = 1 } = b);', '({ a?!: 1 });', '({ a?! });', '({ a?!() {} });', '({ a!?: 1 });', 'a = { b ? !!c : d;',
  'abstract class A { abstract a = 1; }', "class A { 'constructor' = 1; }", "class A { ['constructor'] = 1; }", 'class A { static constructor() {} }', 'class A { a!; }', 'class A { a!: number = 1; }', 'abstract class A { abstract a!: number; }', 'class A { a!: number; }',
  'a?.b`c`;', 'a?.b.c`d`;', '(a?.b)`c`;', 'class A { #a; b() { return #a in this; } }', 'class A { #a; b() { return this in #a; } }', 'class A { #a; b() { return #a + 1; } }', 'class A { #a; b() { return 1 + #a; } }',
  'type A = { [K in B]: C; d: E };', 'type A = { [K in B]: C };', 'interface A { a = 1; }', 'type A = { a: number = 1 };', 'enum A { [b] = 1 }', "enum A { ['b'] = 1 }", 'enum A { 1 = 2 }', 'enum A { 1n }', "enum A { 'b' = 2 }", 'import a = require(b);', "import a = require('b');", 'import type a = b.c;', "import type a = require('b');",
  '1++;', '--a?.b;', 'a?.b++;', '(a as any)++;', '++(a!);', 'f()--;', '-f();',
  "import type a, { b } from 'c';", "import type a, * as b from 'c';", "import type a from 'c';", "import a, { b } from 'c';", "import defer { a } from 'b';", "import defer a from 'b';", "import defer * as a from 'b';", 'import a from b;', 'import a from `b`;', "import { a } from 'b' with { c: d };", "import { a } from 'b' with { c: 'd' };", "export { a } from 'b' with { c: 1 };", "type A = import('b', { with: { c: 'd' } });", "type A = import('b', { with: { c: `d` } }).E;", "type A = import('b', { with: { c: d } });", "type A = import('b', { with: { c: 1++ } });", "type A = import('b', { with: { c: 1++ } }).E<>;", 'export * from b;', 'export { a } from b;', 'export { a };', "export { 'a' };", "export { 'a' as b };", "export { 'a' as b } from 'c';", "export { a as 'b' };",
  'import();', "import('a', b);", "import('a', b, c);", "import.defer('a');", 'import.defer;', 'import.meta;', 'import.meta.a;', 'import.a;', 'new.target;', 'function f() { new.target; }',
  'class {}', 'export class {}', 'export default class {}', 'class A extends {}', 'class A extends B, C {}', 'class A extends B extends C {}', 'class A implements B extends C {}', 'class A implements B implements C {}', 'class A implements {}', 'class A implements B, C.D<E> {}', 'class A implements B() {}', 'class A implements B?.C {}', 'class A extends B() {}', 'const a = class extends B, C {};',
  'interface A implements B {}', 'interface A extends {}', 'interface A extends B extends C {}', 'interface A extends B() {}', 'interface A extends B?.C {}', 'interface A extends B, C<D> {}',
  'abstract class A { abstract a() {} }', "abstract class A { abstract 'a b'() {} }", 'abstract class A { abstract /* c */ a() {} }', 'abstract class A { abstract get a() { return 1; } }', 'abstract class A { abstract set a(b) {} }', 'abstract class A { abstract a(); abstract get b(); }', 'interface A { get a(): number; set a(b) }',
  '({ a(); });', '({ get a() });', '({ set a(b), c });', '({ a() } = b);', 'for ({ a() } of b) {}', 'declare global;', 'declare global {}', 'namespace a;', 'namespace a.b;', 'namespace a.b {}', "declare module 'a';", 'module a;',
  'for (const a, b of c) {}', 'for (let a, b in c) {}', 'for (let a = 1 of b) {}', 'for (let a = 1 in b) {}', 'for (var a = 1 in b) {}', 'for (let a: number of b) {}', 'for (let a: number in b) {}', 'for (f() of b) {}', 'for (1 in b) {}', 'for (a?.b of c) {}', 'for (a.b of c) {}', 'for ([a] of b) {}', 'for ({ a } in b) {}', 'for (a! of b) {}', 'for (const of b) {}',
  '({ a: 1 } = b);', '({ a: b.c } = d);', '({ a: b = 1 } = c);', '({ a: 1 = 2 } = c);', '({ a: f() } = b);', '({ a: [b, f()] } = c);', '({ ...f() } = b);', '({ ...{ a } } = b);', '({ ...a = 1 } = b);', '[f()] = a;', '[a, , b.c, { d }] = e;', '[a = 1, f() = 2] = b;', '[...a = 1] = b;', '[...f()] = b;', '[...[a]] = b;', 'for ([f()] of a) {}', 'for ({ a: f() } in b) {}', 'a<b> = c;', '(a<b>) = c;', 'a<b> += c;', 'a<b>++;', '[a<b>] = c;', '({ a?() {} });', '({ a!() {} });', '({ a() {} } = b);', '({ get a() { return 1; } } = b);', '[{ a = 1 }];', 'f({ a = 1 });', '({ a: { b = 1 } });', '({ a: a?.b } = c);', '[a?.b] = c;', '[a!, b as any, <any>c, d satisfies any] = e;', '[(a), ([b]), ({ c })] = d;', '[...a, b] = c;', 'async ({ a = 1 });', 'async ({ a = 1 }) => {};', '({ a: { b = 1 } } = c);', "import defer * as a from 'b'; 1++;", "import.defer('a', 1++);",
  // check-modifiers.ts
  '@a function f() {}', '@a enum B {}', '@a interface B {}', '@a class B {}', 'const a = @b class {};', 'class A { @b c(); c() {} }', 'class A { @b c() {} }', 'class A { @b constructor() {} }', 'class A { constructor(@b c) {} }', 'function f(@a b) {}', 'class A { c(@b this: D) {} }', 'class A { c(@b d) {} }', 'const a = class { c(@b d) {} };', 'class A { get c(@b d) {} }', 'class A { set c(@b d) {} }', 'class A { @b c; }', 'const a = class { @b c; };', 'abstract class A { @b abstract c; }', 'abstract class A { @b abstract c(); }', 'class A { @b static {} }', 'class A { @b [c: string]: D }',
  'interface A { public a: B; }', 'interface A { static a(): B; }', 'interface A { readonly a: B; }', 'interface A { readonly a(): B; }', 'interface A { public [a: string]: B; }', 'class A { static [a: string]: B; }', 'class A { public [a: string]: B; }', 'class A { readonly [a: string]: B; }', 'type A<public B> = B;', 'type A<in B> = B;', 'interface A<in out B> {}', 'class A<const B> {}', 'function f<in A>() {}', 'function f<const A>() {}', 'type A = <in B>() => B;', 'class A { in a; }', 'class A { readonly a() {} }', 'readonly class A {}', 'class A { readonly a; }',
  'class A { declare a() {} }', 'class A { declare a; }', 'class A { declare constructor(); }', 'declare using a = b;', 'declare await using a = b;', 'abstract function f() {}', 'abstract interface A {}', 'abstract let a;', 'class A { abstract constructor() {} }', 'type A = abstract new () => B;', 'abstract export class A {}', 'export abstract class A {}', 'static class A {}', 'public function f() {}', 'namespace A { private let a; }', 'private a;', 'class A { accessor a() {} }', 'class A { accessor a; }', 'accessor class A {}', 'async class A {}', 'async let a;', 'class A { async a; }', 'class A { async get a() {} }', 'async enum A {}', 'async function f() {}',
  'function f(static a) {}', 'class A { constructor(export a) {} }', 'class A { constructor(declare a) {} }', 'class A { constructor(async a) {} }', 'class A { public private a; }', 'class A { private a; protected public b() {} }', 'class A { constructor(public private a) {} }', 'class A { constructor(public a); }', 'class A { constructor(public a) {} }', 'class A { b(readonly a) {} }', 'function f(override a) {}', 'class A { constructor(public ...a) {} }', 'class A { constructor(private { a }) {} }', 'class A { constructor(readonly [a]) {} }', 'class A { constructor(public a = (b) => b) {} }', 'class A { constructor(a = (public b) => b) {} }', '({ public a: 1 });', '({ declare a: 1 });', '({ async a() {} });', '({ async get a() {} });', '({ static a() {} });', '({ readonly a });', '({ export a() {} });',
  // convert.ts
  'f<>();', 'new A<>();', 'f<>`a`;', 'let a: B<>;', 'let a: typeof b<>;', "let a: import('b').c<>;", 'class A extends B<> {}', 'class A implements B<> {}', 'a<>;', 'function f<>() {}', 'class A<> {}', 'interface A<> {}', 'type A<> = B;', 'let a: <>() => void;', 'let a: new <>() => void;', 'class A { b<>() {} }', 'interface A { b<>(): void }', 'interface A { <>(): void }', 'interface A { new <>(): void }', 'const a = <>() => 1;', 'let a: ?string;', 'let a: string?;', 'let a: *;', 'let a: !string;',
  // JSDoc types, `unique`, and what TypeScript 7.1 reads otherwise than 6 (tools/syntax_fuzz.mjs).
  'let a: ?;', 'let a: ?string | boolean;', 'let a: !string | boolean;', 'let a: ??string;', 'let a: *=1;', 'let a: function();', 'let a: function(string): c;', 'let a: function(new: A, b): c;', 'let a = <function (x: number) {}>b;', '(<(function (x: number) {});',
  'let a: A?[];', 'type A = (a: ?, b?: *) => ?;', 'let a: A?? = 1;', 'let a: A?!;', '[this] = a;', '[this = 1] = a;', '({ a: this } = b);', '[...this] = a;', 'for (this of a) {}', 'for (this in a) {}', 'function a(this = 1) {}',
  'for (let ;;) {}', 'for (var ; a;) {}', 'for (let of a) {}', 'a = {b?#! : string};', 'a #! b;', '#!a', ' #!a', 'export export as namespace A;', 'typeof @a export default class Name {}', 'new @a\nexport default class {}', 'a = @b export class {};', 'a = @b export class C {};', 'abstract export class A {}',
  'import a from aw\\u0061it;', 'import { a } from await;', 'import aw\\u0061it from "a";', 'export * from aw\\u0061it;', 'import "a" with { aw\\u0061it: "b" };', 'a_ ? b_.5 : c;', 'a_.5;', 'a_. 5;', 'let a: b. <c>;', 'let a: b. <>;', 'a.<b>();', 'a = 0b', 'a = 0x', 'a = 0O', 'a = 0b;', 'a = 0', 'a = 0n', 'a = 01', 'a = 0b1',
  '@await a\nexport ', '@await a\nexport default class {}', '@await export default class {}', '@await class A {} export {};',
  'let a: unique Foo;', '<unique Foo>x;', 'let a: typeof A.#foo;', 'class A {static #foo; static foo() {return (this as typeof A.#foo;}}', 'class A { constructorprivate a: b; }', '(await {a: 1})[0];', '(await {a: 1})[0]; b;', 'let a: const;', 'this = a;',
  'export type default Z = a;', 'export type as Z = a;', 'export type = a;', 'export type @a;', 'export source a;', 'source a;', 'export defer a;',
  "import source { a } from 'b';", "import source * as a from 'b';", "import source 'a';", 'import source();', "import source from 'a';", "import source, { a } from 'b';", 'import source = a.b;', 'import source a = b;',
  'class A { source static b = 1; }', 'class A { source b; }', 'source\na;', 'let source = 1;', 'interface A { source b: c }', 'import.source(a);', 'import.source;', 'import.sourc\\u0065(a);', "import sourc\\u0065 a from 'b';", "import < 'a';", "import<\n'a'\n)",
  "export type => { default as a } from './b' with { c: 'd' };", 'export type\n= a;',
  '\uFFFD', 'a\uFFFD', 'a \uFFFD b', '"\uFFFD"', '// \uFFFD', '/\uFFFD/;', '`\uFFFD`', '\uFFFDa;',
  '/a\u2028b/;', '/a\\\u2029/;', '/[\u2028]/u;', '/é†‧\u2027\u202a/;',
  'export export const a = 1;', 'async export function a() {}', 'declare export const a: b;', 'export export default class {}', 'export export default function () {}', "export import type a from 'b';", "declare export * from 'a';", 'export export declare namespace A {}',
  'class A await {}', 'function a() await {}', 'function a await (b);', 'enum A await {}', 'interface A await {}', 'namespace A await {}', 'switch (a) await {}', 'try await {}', 'a = b ? c await d;', 'a await b;',
  // The order of the conversion.
  'f<>(1++);', '1++; 2++;', 'if (1++) 2++; else 3++;', 'while (1++) 2++;', 'for (1++; 2++; 3++) 4++;', 'for (a of 1++) 2++;', 'function f(a = 1++): B<> { 2++; }', 'function f<>(a = 1++) {}', 'function f<A = B<>>(a: C<>): D<> {}', 'class A<B = C<>> extends D<> { e = 1++; }', 'class A extends f(1++)<> { [2++] = 3++; }', '1++ ? 2++ : 3++;', 'try { 1++; } catch { 2++; } finally { 3++; }', 'try {} catch { 2++; } finally { 3++; }', 'switch (1++) { case 2++: 3++; }', 'a[1++] = 2++;', 'new (f(1++))<>(2++);', 'f(1++)(2++);', 'f(1++)`${2++}`;', 'with (1++) 2++;', 'enum A { b = 1++ }', 'let a: B<> = 1++;', '<A<>>1++;', '1++ as A<>;', 'type A = B<> extends C<> ? D<> : E<>;', 'type A = B<>[C<>];', 'type A = { [K in B<> as C<>]: D<> };', 'interface A extends B<> { c: D<> }', "import('a' + 1++, 2++);", 'a: 1++;', 'class A { [1++]() { 2++; } }', 'class A { static {} }', 'class A { static { let a; 1++; } [2++]; }', '({ [1++]() { 2++; } });', '({ a: 1++, b: { c() } });', '[{ a() }] = b;', '[{ a() }];', '({ a: { b() } } = c);', '({ ...{ a() } } = b);', 'namespace a.b { 1++ }', '@a(1++) class B { c = 2++; }', 'class A { @b(1++) c(d = 2++) { 3++; } }', 'class A { constructor(@b(1++) c = 2++) {} }', 'class A { @b(1++) [2++]: C<> = 3++; }',
];
const tsx = [
  'export function A(b>{c.await}{c.d}</div>; }',
  '<#a-b/>', '<a-#b/>', '<#a.b/>', '<a>', '<a><b></a>', '<><b>', '<a b={1++}>{2++}</a>;', '<a>{1++}</a>;', '<a.#b />;', '<a.#b></a.#b>;', 'class A { #b; c() { return <this.#b />; } }', '<a<> />;', '<a<> b={1++}></a>;', '<a b={1++} {...f(2++)} />;', '<a:b />;', '<a /><b />', 'const a = <T>(b: T) => b;', 'const a = <T,>(b: T) => b;', '<a>{', '<a b= />', '<a>é</b>',
];

const check = (code, jsx) => {
  try {
    parse(code, { jsx, filePath: jsx ? 'a.tsx' : 'a.ts', range: true, loc: true, sourceType: 'module', setExternalModuleIndicator: () => {}, suppressDeprecatedPropertyWarnings: true });
    return [code, jsx, null, 0];
  } catch (error) {
    if (error.location === undefined) throw error;
    return [code, jsx, error.message, error.location.start.offset];
  }
};
const cases = [...ts.map(code => check(code, false)), ...tsx.map(code => check(code, true))];
const file = path.join(root, 'tests/syntax_error_cases.json');
fs.writeFileSync(file, `{"versions":${JSON.stringify({ '@typescript-eslint/typescript-estree': version('@typescript-eslint/typescript-estree'), typescript: version('typescript') })},\n"cases":[\n${cases.map(entry => JSON.stringify(entry)).join(',\n')}\n]}\n`);
console.log(`${cases.length} cases, ${cases.filter(entry => entry[2] !== null).length} of them errors, ${new Set(cases.map(entry => entry[2])).size - 1} messages`);

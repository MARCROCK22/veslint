import React, {memo, forwardRef as forward, type lazy, createContext} from 'react';
import * as All from 'react';
import type {createRef} from 'react';
import wrap, {default as wrapped, promise, 'default' as quoted} from 'p-debounce';
import * as debounce from 'p-debounce';
import throttle from 'lodash/throttle.js';
import once from 'lodash-es/once';
import nope from 'lodash/map';
import stylistic from '@stylistic/eslint-plugin';
import {promisify} from 'node:util';
import required = require('memoize');
declare const key: string, list: any[], local: any;
declare function init(...values: any[]): any;
export const exported = 1;

init();
local.a.b(init(), init());
new Map();
new Map;
init`a${init()}`;
import('x');
await import('x');
init()()?.();
init(init(globalThis.a = 1), init());
globalThis.a = init(1);
Object.assign(globalThis, init());
delete globalThis[init()];
for (globalThis.a of init()) init();

// Known ones.
memo(init);
memo(init());
memo(() => init());
React.memo(init);
React['memo'](init);
React[key](init);
React?.memo?.(init);
(React as any).memo!(init);
React(init);
React.memo.memo(init);
All.memo(init);
All.default.memo(init);
All(init);
new (memo as any)(init);
forward(init);
lazy(init);
createRef();
memo(forward(createContext(init)));
memo`a`;
wrap(init);
wrapped(init);
quoted(init);
promise(init);
wrap.promise(init);
debounce.default(init);
debounce.promise(init);
debounce.default.promise(init);
debounce(init);
throttle(init, 1);
once(init);
nope(init);
stylistic.configs.customize({});
stylistic.configs['customize']({});
stylistic.customize({});
promisify(init);
required(init);

// Destructured.
const {memo: a, ['forwardRef']: b, 'lazy': c, createContext: d = init, ...rest} = React as any;
let {memo: e} = React;
const {configs: {customize}} = stylistic, {default: f} = debounce;
a(init), b(init), c(init), d(init), rest(init), e(init), customize(init), f(init);
const alias = memo;
alias(init);
{
	const memo = init;
	memo(init);
}

// Annotated ones.
/* @__PURE__ */ init();
/* #__PURE__ */ new Map();
/* a #__PURE__ b */ init(init());
/** @__PURE__ */ init().a.b();
const pure = /* @__PURE__ */ init();
const parenthesized = /* @__PURE__ */ ((init()) as any)!;
const inner = (/* @__PURE__ */ (init()));
const line = // @__PURE__
	init();
const both = /* @__PURE__ */ // why
	init();
const other = /* PURE */ init();
const chained = /* @__PURE__ */ local?.a(init);
const callee = /* @__PURE__ */ init()();
const tagged = /* @__PURE__ */ init`a`;
/* @__PURE__ */ local.a, init();
init(/* @__PURE__ */ init());

function g(a = init()) { init(); }
const arrow = () => init();
class A extends init() {
	static a = init();
	b = init();
	[init()] = 1;
	static { init(); }
	@init() m(@init() a: any) { init(); }
}
(function () { init(); })();
enum E { a = init() }
namespace Space { init(); }
type T = typeof import('x');
export default init(memo(init()));
export {arrow, init};

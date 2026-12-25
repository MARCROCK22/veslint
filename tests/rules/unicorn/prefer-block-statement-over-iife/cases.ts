/* Comments and Unicode: ñ 😀 */
export {};
(function () { const a = 'ñ'; })();
(() => { let a = 1; })();
(function () { const a = 1; }());
;(() => { /* kept */ })() /* lost */;
/* before */ (() => { const 名前 = '😀'; }) /* inside */ ();
(() => { function a() { return this; } class B { c = this; } })();
(function () { function a() { return arguments; } })();
(function () { () => this; })();
(function () { () => arguments; })();
(function () { new.target; })();
(() => { this; new Date(); })();
(() => { return; })();
(() => { var a = 1; })();
(() => { for (var a of []) {} })();
(() => { eval('1'); })();
(() => { (0, eval)('1'); const f = () => { return 1; }; })();
(() => { 'use strict'; const a = 1; })();
(function named() { const a = 1; })();
(async () => { const a = 1; })();
(function* () { const a = 1; })();
((a) => { const b = a; })(1);
((a?: number) => { const b = a; })();
((() => { const a = 1; }) as () => void)();
(() => { const a = 1; })!();
(() => { const a = 1; })?.();
(() => 1)();
void (() => { const a = 1; })();
const value = (() => { const a = 1; })();
if (value) (() => { const a = 1; })();
(function (this: void) { const a = 1; })();
(<T,>() => { const a = 1; })();
((): void => { const a = 1; })();
(function () { type A = typeof this; class C { static { this; } [this as any] = 1; } })();
label: (() => { const a = 1; })();
(() => { const a = 1; })()
(() => { const b = 1; })()

// The type of a property a function gets by an assignment that reads the same property, and of a constant
// a template literal uses before its declaration.
function f(): void {}
f.p = f.p || function () { return 1; };
f.q = f.q ?? {};
f.r = f.p;
f.s = f.s || [];
f.t = f.t || 0;
f.u = f.u || (() => {});
f.v = f.v || class {};
if (f.p) {}
if (f.q) {}
if (f.r) {}
if (f.s) {}
if (f.t) {}
if (f.u) {}
if (f.v) {}
const g = () => {};
g.p = g.p || {};
g.a = 1;
g.a = 'x';
g.b = undefined;
if (g.p) {}
if (g.a) {}
if (g.b) {}
const h = function () {};
h.deep = {};
h.deep.er = h.deep.er || 1;
h.missing.er = h.missing.er || 1;
h['quoted'] = h['quoted'] || {};
if (h.deep) {}
if (h.quoted) {}
class K {}
K.p = K.p || {};
export namespace N { export function inner() {} inner.p = inner.p || {}; if (inner.p) {} }
export { f, g, h, K };

if (`${late}a`) {}
if (`${late}`) {}
if (`${nothing}`) {}
const before = `${late} b`, beforeEmpty = `${nothing}`, number = `${count}`;
const late = 'b', nothing = '', count = 0;
if (before) {}
if (beforeEmpty) {}
if (number) {}
if (`${late}a`) {}
if (`${late}`) {}
if (`${nothing}`) {}
if (`${nothing}${nothing}`) {}
if (`${count}`) {}
if (`` + nothing) {}
const typed: string = `${late}`, constant = `${late}` as const, again = `${constant}${typed}`;
if (typed) {}
if (constant) {}
if (again) {}
enum E { A = 'a', B = `${E.A}b`, C = `${''}`, D = 1, F = `${E.D}` }
if (`${E.A}`) {}
if (`${E.C}`) {}
if (`${E.D}`) {}
if (E.C) {}
if (E.B) {}
switch (late) { case `${late}`: case `${before}`: break; }

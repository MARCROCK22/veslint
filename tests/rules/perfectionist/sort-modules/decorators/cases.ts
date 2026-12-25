declare const Dec: any;
declare function make(value: unknown): any;
@Dec
class B { @Dec property: A | undefined; @Dec typed!: A; }
@Dec class A { constructor(value: C) {} method(@Dec one: D, ...rest: E[]) {} }
class C {}
class D {}
class E {}
export @make(Z) class Y {}
class Z {}
@make(X)
export class W {}
class X {}
class V { method(@make(U) one, @make(T) two = 1, @make(S) ...rest) {} }
class U {}
class T {}
class S {}
@make(Q.name)
export default class R {}
class Q { static name2 = 1; later() { return P; } }
class P {}
export { A, B };

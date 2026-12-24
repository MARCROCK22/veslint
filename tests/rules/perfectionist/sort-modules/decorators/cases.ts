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
export { A, B };

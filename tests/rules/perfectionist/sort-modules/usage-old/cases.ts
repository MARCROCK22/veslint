type D = { value: C; other: E };
interface C {}
interface E { c: C }
interface A { b: B }
type B = { [K in keyof D]: K };
type K = 1;
class Base extends Inner { method() { return Later; } }
class Inner {}
class Later {}
function zeta(parameter: A) { return alpha(); }
function alpha() { return beta(); }
function beta() {}
export { Base, zeta };

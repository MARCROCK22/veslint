type D = { value: C; other: E };
interface C {}
interface E { c: C }
interface A { b: B; space: Space.Inner }
type B = keyof D;
class Inner {}
class Base extends Inner { method() { return Later; } }
class Later {}
function zeta() { return alpha(); }
function alpha() { return beta(); }
function beta() {}
export type { A, B };
export { Base, zeta };

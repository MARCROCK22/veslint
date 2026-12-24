interface D { value: C; other: E }
interface C {}
interface E { c: C }
interface A { b: B }
interface B {}
function zeta() { return alpha(); }
function alpha() { return beta(); }
function beta() {}
type T = typeof Values.X;
namespace Values { export const X = 1; }

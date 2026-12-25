// An `infer` type belongs to the closest conditional type whose `extends` clause has it.
type InBranch<T> = T extends [infer A] ? (T extends (x: infer B) => infer C ? [A, B, C] : [A, B]) : A;
type InCheck<T> = (T extends infer D ? D : never) extends infer E ? [D, E] : [D, E];
type Nested<T> = T extends { a: T extends (infer F)[] ? F : never; b: infer G } ? [F, G] : [F, G];
type InFunction<T> = T extends (f: <U>(u: (U extends infer H ? H : never)) => infer I) => infer J ? [H, I, J] : never;
type InMapped<T> = T extends { [K in infer L extends string]: { [M in K]: infer O } } ? [L, O] : never;
type InInterface<T> = T extends { m(a: infer P): infer Q; new (a: infer R): infer S } ? [P, Q, R, S] : never;
type Constraint<T> = T extends [infer V extends (T extends infer W ? W : never)] ? [V, W] : never;
type Outside = infer X;
type OutsideTrue<T> = T extends string ? infer Y : infer Z;
type OutsideFunction<T> = T extends string ? (a: infer Y) => Y : never;
export type { InBranch, InCheck, Nested, InFunction, InMapped, InInterface, Constraint, Outside, OutsideTrue, OutsideFunction };

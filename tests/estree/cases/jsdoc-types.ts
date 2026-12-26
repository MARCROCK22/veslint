// JSDoc types outside of a comment: TypeScript's parser reads them (its checker reports them), and
// typescript-estree copies its nodes.
let a: ?string | boolean;
let b: string?;
let c: !string;
let d: string!;
let e: *;
let g: !string | boolean;
let h: ?(A | B)!;
let i: Array<?>;
let j: Array<?string>;
let k: [?, *, !A];
let l: ?A[];
let m: !A[];
let o: { a: ?, b: *; c: !B };
let p: /* a */ ? /* b */ C;
let q = x as !T;
type R = A extends ?B ? C : D;
function t(u: ?number, v: !number = 1): *{}
type Y = keyof ?A;
type Z = keyof !A | B;
let twice: ??string, all: *=1, either: string | ??null, mixed: ?!number, spaced: ? ? string;
type Twice = (a: string) => ??void;
let dotted: Array.<string>, apart: Promise. <number>, both: import('./a').Box. /* a */ <A.B.<string>>;

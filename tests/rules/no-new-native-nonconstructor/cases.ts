// Reported.
const a = new (Symbol as any)('x');
const b = new (BigInt as any)(1);

// Not reported.
const c = Symbol('x');
const d = BigInt(1);
function shadow(Symbol: any) {
  return new Symbol();
}

// Reported (TypeScript reports them too).
// @ts-expect-error
const e = new Symbol('x');
// @ts-expect-error
const f = new BigInt(1);

// The suggestion to remove `new` (10.17.0).
// @ts-expect-error
const g = new Symbol;
// @ts-expect-error
const h = new (Symbol);
// @ts-expect-error
const i = new /* c */ Symbol();
// @ts-expect-error
const j = new // c
  Symbol('x');
// @ts-expect-error
const k = new
  BigInt(1);
// @ts-expect-error
const l = new BigInt( /* c */ );
declare let m: any;
m = c
// @ts-expect-error
new (Symbol)('x')
m = c;
// @ts-expect-error
new (BigInt)
// @ts-expect-error
const n = (new Symbol).description;
// @ts-expect-error
const p = new Symbol<string>;

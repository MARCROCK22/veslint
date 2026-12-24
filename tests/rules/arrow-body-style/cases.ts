declare const a: any;
declare function g(): void;

// Reported with "as-needed".
const f1 = () => {
  return 1;
};
const f2 = () => { return { x: 1 }; };
const f3 = () => {
  return a, 1;
};
const f4 = () => {
  // comment
  return a;
};
const f5 = (): number => {
  return 1;
};
const f6 = () => {
  return;
};
const f7 = () => { return a }
[1].map(g);
for (const f8 = () => { return 'x' in a; }; ; ) {}

// Not reported.
const k1 = () => 1;
const k2 = () => {
  g();
};
const k3 = () => {
  g();
  return 1;
};
const k4 = () => {};

// What follows would continue the value, or the expression of a class field (10.17.0).
const n1 = () => { return a }
/x/.test('x');
const n2 = () => { return a }
`x`.split('');
const n3 = () => { return a }
'x'.split('');
class F {
  a = () => { return 1 }
  *gen() {}
  b = () => { return 1 }
  in = 1
  c = () => { return 1 }
  instanceof() {}
  d = a ? 1 : () => { return 1 }
  ['e'] = 1
  f = () => { return 1 };
  *gen2() {}
  g = () => { return 1 }
  h = 1
}

// Keys that are computed, and initializers whose branches have the property or not.
declare const cond: boolean;
declare const key: 'a' | 'b';
declare const optionalKey: 'a' | 'c';
declare const missingKey: 'a' | 'z';
declare const wide: string;
declare const numberKey: 0 | 1;
declare const symbolKey: unique symbol;
declare const source: { a: string; b: string; c?: string; 0: string; 1: string; [symbolKey]: string };
const fixed = 'a';
const { [key]: k1 = '' } = source;
const { [optionalKey]: k2 = '' } = source;
const { [missingKey]: k3 = '' } = source as any as { a: string };
const { [wide]: k4 = '' } = source as Record<string, any>;
const { [numberKey]: k5 = '' } = source;
const { [symbolKey]: k6 = '' } = source;
const { [fixed]: k7 = '' } = source;
const { ['a']: k8 = '', [`b`]: k9 = '', ['a' + '']: k10 = '', [`${'a'}`]: k11 = '' } = source;
const { [cond ? 'a' : 'b']: k12 = '', [0]: k13 = '', '0': k14 = '', 0x1: k15 = '' } = source;
function parameter<K extends 'a' | 'b', L extends keyof typeof source>(k: K, l: L) {
  const { [k]: p1 = '' } = source;
  const { [l]: p2 = '' } = source;
  return [p1, p2];
}
const enumLike = { A: 'a' } as const;
const { [enumLike.A]: k16 = '' } = source;

// Conditions in the initializer.
const { a: c1 = '' } = cond ? { a: '' } : {};
const { a: c2 = '' } = cond ? { a: '' } : { a: 'b' };
const { a: c3 = '' } = cond ? { a: '' } : { b: 'b' };
const { a: { b: c4 = '' } } = cond ? { a: { b: '' } } : { a: {} };
const { a: { b: c5 = '' } } = { a: cond ? { b: '' } : {} };
const { a: { b: c6 = '' } } = { a: cond ? { b: '' } : { b: 'x' } };
const { a: [{ b: c7 = '' }] } = { a: [cond ? { b: '' } : {}] };
const [{ b: c8 = '' }] = [cond ? { b: '' } : {}];
const [{ b: c9 = '' }] = cond ? [{ b: '' }] : [{}];
const [{ b: c10 = '' }] = [...[{ b: '' }]];
const { a: c11 = '' } = { a: '' } || {};
const { a: c12 = '' } = (cond ? { a: '' } : {}) as { a?: string };
const { a: { b: c13 = '' } = cond ? { b: '' } : {} } = { a: { b: '' } } as { a?: { b: string } };
const { a: { b: c14 = '' } = cond ? { b: '' } : { b: 'x' } } = {} as { a?: { b: string } };
const { ['a']: { 'b': c15 = '' } } = { 'a': cond ? { ['b']: '' } : { [`b`]: 'x' } };
const { a: { b: { c: c16 = '' } } } = cond ? { a: { b: { c: '' } } } : { a: { b: cond ? { c: '' } : {} } };
const { [key]: c17 = '' } = cond ? { a: '', b: '' } : { a: '' };
const { a: c18 = '' } = cond ? { ...source } : { a: '' };
const { a: c19 = '' } = cond ? { get a() { return ''; } } : { a() { return ''; } };
for (const { a: c20 = '' } of [cond ? { a: '' } : {}]) void c20;
let assigned: string;
({ a: assigned = '' } = cond ? { a: '' } : {});
({ a: assigned = '' } = source);
({ [key]: assigned = '' } = source);
function withDefault({ a = '' }: { a?: string } = cond ? { a: '' } : {}) { return a; }
function withRequired({ a = '' }: { a: string } = cond ? { a: '' } : { a: 'x' }) { return a; }
const arrow: (o: { a: string; b?: string }) => void = ({ a = '', b = '', ...rest }) => void [a, b, rest];
export {
  assigned, arrow, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12, c13, c14, c15, c16, c17, c18, c19, k1, k2, k3, k4, k5,
  k6, k7, k8, k9, k10, k11, k12, k13, k14, k15, k16, parameter, withDefault, withRequired,
};

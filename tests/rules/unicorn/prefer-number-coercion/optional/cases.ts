// The calls and members of globals in optional chains, whose node is inside a ChainExpression.
declare const text: string;
declare const list: ArrayLike<number>;
declare const source: { a: number };

export const calls = [
  globalThis?.parseInt(text, 10),
  globalThis?.parseFloat(text),
  Number?.parseInt(text, 10),
  Number?.parseFloat(text),
  Number.parseInt?.(text, 10),
  Number.parseFloat?.(text),
  parseInt?.(text, 10),
  (Number?.parseFloat)(text),
  (Number?.parseFloat(text)),
  Number?.parseFloat(text)!,
  Number?.parseFloat(text).toFixed(),
  globalThis?.isNaN(1),
  isFinite?.(1),
];
export const members = [
  Number?.NaN,
  Number?.POSITIVE_INFINITY,
  globalThis?.NaN,
  -globalThis?.Infinity,
  globalThis?.Number.NEGATIVE_INFINITY,
  (Number?.NaN).toFixed(),
  Math?.PI,
];
export const others = [
  Math?.pow(2, 3),
  Math.pow?.(2, 3),
  Object?.assign({}, source),
  Object.assign?.({}, source),
  RegExp?.('a', 'u'),
  globalThis?.RegExp('[', 'u'),
  RegExp?.$1,
  Array?.from(list),
  Array.from?.(list),
  Array?.(3),
  globalThis?.Array(1, 2),
  Buffer?.from(text, 'base64'),
  globalThis?.structuredClone?.(source),
  Symbol?.('a'),
  Promise?.all([1]),
  Promise.resolve?.(1),
  String?.(text),
  Object?.prototype.hasOwnProperty.call(source, 'a'),
  []?.slice.call(list),
  Array.prototype.slice?.call(list),
  Reflect?.has(source, 'a'),
  JSON?.parse(JSON?.stringify(source)),
];

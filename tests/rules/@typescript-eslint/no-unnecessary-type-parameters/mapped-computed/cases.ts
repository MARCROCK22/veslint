// no-unnecessary-type-parameters: the template of an instance of a generic mapped type that TypeScript
// computed before the rule asks (it compared the instance with another mapped type), and one it did not.
declare const flag: boolean;
declare function mapKeys<M>(value: M): { [K in keyof M]: string };
declare function mapValue<M, V>(value: M, other: V): { [K in keyof M]: V };
declare function mapBoth<M>(value: M): { [K in keyof M]: M[K] };
declare function mapRenamed<M, V>(value: M, other: V): { [K in keyof M as `get${K & string}`]: V };

function branches<T, U>(a: T, b: U) {
  return flag ? mapKeys(a) : mapKeys(b);
}
function branchesValue<T, U, V>(a: T, b: U, c: V) {
  return flag ? mapValue(a, c) : mapValue(b, c);
}
function branchesSame<T>(a: T) {
  return flag ? mapKeys(a) : mapBoth(a);
}
function branchesRenamed<T, V>(a: T, b: V) {
  return flag ? mapRenamed(a, b) : mapRenamed(a, 1);
}
function returned<T, V>(a: T, b: V) {
  if (flag) {
    return mapValue(a, b);
  }
  return mapValue(a, 'x');
}
function alone<T>(a: T) {
  return mapKeys(a);
}
function aloneValue<T, V>(a: T, b: V) {
  return mapValue(a, b);
}
function compared<T, U>(a: T, b: U) {
  let value = mapKeys(a);
  const other: { [K in keyof T]: string } = value;
  value = other;
  return value;
}
// Two instances of the same mapped type, and many of them.
function twice<T>(a: T) {
  return { one: mapKeys(a), two: mapKeys(a) };
}
function many<K extends string, V>(k: K, v: V): { a: { [P in K]: V }; b: { [P in K]: V }; c: { [P in K]: 1 } } {
  return null!;
}
export { alone, aloneValue, branches, branchesRenamed, branchesSame, branchesValue, compared, many, returned, twice };

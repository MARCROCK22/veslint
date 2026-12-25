// The place of an array pattern has its type annotation, and that of a parameter its `?`.
declare const list: any[];
declare const pair: [any, any];
const [a]: string[] = list;
const [b]: [string, string] = pair;
function first([e]: string[] = list, [f]: [string, string] = pair) {
  return [e, f];
}
const { inner: [g] }: { inner: string[] } = { inner: list };
export { a, b, first, g };

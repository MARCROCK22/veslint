// unicorn/no-immediate-mutation with checkCollections (81.0.2) at false: only arrays and objects.
declare const value: { a: number }, other: Set<object>, enabled: boolean;
const set = new Set<object>();
set.add(value);
const weak = new WeakMap<object, number>();
weak.set(value, 1);
let later = other;
later = new Set();
later.add(value);
const array: number[] = [];
array.push(1);
const object: Record<string, number> = {};
object.a = 1;
Object.assign(object, value);
const checked: number[] = [];
if (enabled) { checked.push(1); }
const conditional = new Set<object>();
if (enabled) { conditional.add(value); }
export { set, weak, later, array, object, checked, conditional };

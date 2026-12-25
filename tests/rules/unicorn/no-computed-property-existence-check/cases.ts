// unicorn/no-computed-property-existence-check: `object[key]` as a condition, and `key in object`.
declare const object: Record<string, { a: number }>;
declare const numbers: number[];
declare const booleans: Record<string, boolean>;
declare const key: string;
declare const map: Map<string, number>;
declare const set: ReadonlySet<string>;
declare const text: string;
declare const deep: { nested: Record<string, string>; keys: string[] };
declare let cache: Record<string, any>;
declare let ready: boolean;
declare let index: number;

if (object[key]) { }
if (!object[key]) { }
if (!!object[key]) { }
if (Boolean(object[key])) { }
while (deep.nested[key]) { }
const c1 = object[key] ? 1 : 2;
const c2 = !object[key];
const c3 = ready && !!object[key];
if (ready && object[key]) { }
if (object[key]!) { }
if ((object[key]) as any) { }
if (object?.[key]) { }
if (deep?.nested[key]) { }
if (object[(key, key)]) { }
if (object[/* key */ key]) { }
if ((/* object */ object)[key]) { }
if (numbers[index]) { }
if (numbers[index + 1]) { }
if (object[`${key}é😀`]) { }
for (; object[key];) { }
do { } while (object[key]);
if (object[key].a) { }
function returned() {
  return!object[key];
}

if (key in object) { }
const i1 = key in object;
const i2 = !(key in deep.nested);
const i3 = `${key}` in object;
const i4 = (key as any) in object;
const i5 = key in (object as any);
const i6 = (key) in (object);
const i7 = key /* comment */ in object;
function yielded(this: any) {
  if (key in this) { }
  return key in object;
}
class Own {
  #brand = 1;
  static is(value: object) { return #brand in value; }
  has(name: string) { return name in this && (this as any)[name] ? 1 : 0; }
}
class Child extends Own {
  test(name: string) { if ((super.has as any)[name]) { } }
}

// A cache filled on the first use.
const w1 = cache[key] = !cache[key];
cache[key] = !cache[key];
cache[key + 1] = !cache[key + 1];
cache[key] = !cache[text];
(cache as any)[key] = !cache[key];

// Not reported.
if (object['a']) { }
if (object[0]) { }
if (object[-1]) { }
if (object[`a`]) { }
if (object[1n as any]) { }
if (booleans[key]) { }
if (map[key as any]) { }
if (set[key as any]) { }
if (text[index]) { }
const n1 = object[key];
const n2 = 'a' in object;
const n3 = key in map;
const n4 = -1 in numbers;
for (const name in object) { }

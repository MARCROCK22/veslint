declare const key: string;
declare function dec(...a: any[]): any;
export const objects = [
  { set a(v) {} },
  { get a() { return 1; } },
  { get a() { return 1; }, set a(v) {} },
  { set a(v) {}, b: 1, get a() { return 1; } },
  { set a(v) {}, get 'a'() { return 1; } },
  { set a(v) {}, get ['a']() { return 1; }, set [`a`](v) {} },
  { set 1(v) {}, get '1'() { return 1; }, set 0x10(v) {}, get 16() { return 1; } },
  { set [key](v) {}, get [key]() { return 1; } },
  { set [ key /* c */ ](v) {}, get [(key)]() { return 1; } },
  { set [key + 1](v) {}, get [key+1]() { return 1; }, get [key + '1']() { return 1; } },
  { set [key as string](v) {}, get [key]() { return 1; } },
  { set key(v) {}, get [key]() { return 1; } },
  { set [`${key}`](v) {}, get [`${key}`]() { return 1; } },
  { set a(v) {}, set a(w) {}, get b() { return 1; }, get b() { return 2; } },
  { get: 1, set: 2, set() {}, get() {}, set set(v) {}, get get() { return 1; } },
  { set a(v) {}, ...{ get a() { return 1; } } },
  { set [null as any](v) {}, set [null!](v) {}, get [1n]() { return 1; }, set ['1'](v) {} },
  { set [/a/](v) {}, get ['/a/']() { return 1; } } as any,
  { set 'with "quotes"'(v) {} } as any,
];
export abstract class Members {
  set a(v: number) {}
  static get a() { return 1; }
  get b() { return 1; }
  set b(v) {}
  set #c(v: number) {}
  get c() { return 1; }
  get #d() { return 1; }
  set #d(v) {}
  static set #e(v: number) {}
  get [key]() { return 1; }
  static set [key](v: number) {}
  abstract set f(v: number);
  abstract get g(): number;
  abstract get h(): number;
  set h(v: number) {}
  @dec() private static set i(v: number) {}
  accessor j = 1;
  protected set 'k l'(v: number) {}
  get() {}
  set() {}
  static set = 1;
}
export declare class Ambient {
  get a(): number;
  set b(v: number);
}
export const expression = class { set a(v: number) {} static set a(v: number) {} };
export interface Interface {
  get a(): number;
  set b(v: number);
  get c(): number;
  set c(v: number);
  set [key](v: number);
  set 'd e'(v: number);
  set 1(v: number);
  method(): void;
  get: number;
  set(v: number): void;
}
export type Literal = { set a(v: number); get b(): number; get ['a'](): number; nested: { set a(v: number) } };
Object.defineProperty(objects, 'a', { set(v) {} });
Object.defineProperty(objects, 'a', { get() { return 1; } });
Object.defineProperty(objects, 'a', { set: () => {}, 'get': () => 1 });
Object.defineProperty(objects, 'a', { ['set']: () => {}, get [key]() { return 1; } });
Object.defineProperty(objects, 'a', ({ set: () => {} }));
Object.defineProperty(objects, 'a', { set: () => {} } as PropertyDescriptor);
Object.defineProperty(objects, 'a', { set set(v) {} });
Object.defineProperty({ set: 1 }, { set: 1 } as any, { [key]: 1, ...{ set: 1 } });
Object?.defineProperty(objects, 'a', { set(v) {} });
Object['defineProperty'](objects, 'a', { set(v) {} });
Reflect.defineProperty(objects, 'a', { set(v) {} });
Reflect.defineProperties(objects, { a: { set(v) {} } });
Object.defineProperties(objects, { a: { set(v) {} }, b: { get() { return 1; } }, set: 1 as any });
Object.defineProperties(objects, { ['a']: ({ set(v) {} }), get b() { return { set(v) {} }; } });
Object.create(null, { a: { set(v) {} }, b: { get() { return 1; }, set(v) {} } });
Object.create({ set: 1 }, {});
export function local(Object: any) {
  Object.defineProperty(objects, 'a', { set(v: any) {} });
}
export const { set: renamed } = { set: 1 };

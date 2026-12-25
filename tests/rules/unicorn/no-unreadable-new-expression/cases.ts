declare namespace a {
  namespace b {
    class C { x: number; #y: number; f(): C; static D: typeof C }
  }
}
declare const table: Record<string, new (...all: unknown[]) => { x: number }>;
declare function make(): new () => { x: number };
declare const key: string;

// The members of a new expression.
export const one = new Date().getTime();
export const two = (new Date()).getTime();
export const three = new Date()['getTime']();
export const four = new Date()?.getTime?.();
export const five = new a.b.C().f().x;
export const six = (new Date as Date).getTime();
export const seven = new Date()!.getTime();
export const eight = [new Date()].length;
export const nine = new Map([['ñ 😀', 1]]).get('ñ 😀')!.toFixed();
export const { length } = new Array(3);
new Date()[key as 'getTime']();

// The constructors.
export const simple = [new Date(), new a.b.C(), new (Date)(), new (a.b.C)(), new a.b.C];
export const complex = [
  new (make())(),
  new (make)(),
  new table['x'](),
  new table[key](),
  new (table.x!)(),
  new (table.x as typeof Date)(),
  new (class { x = 1; })(),
  new (key ? Date : a.b.C)(),
  new (function () {} as never)(),
  new (table?.x)(),
  new (a.b).C(),
  new ((0, Date))(),
];
export class Node {
  static make = Node;
  static #hidden = Node;
  self() {
    return [new Node.make(), new Node.#hidden(), new this.type(), new new.target()];
  }
  type = Node;
}
export class Child extends Node {
  other() {
    return new (super.self as never)();
  }
}
export const inner = new (new a.b.C().f as never)();
export const both = new (new Date().constructor as never)().x;

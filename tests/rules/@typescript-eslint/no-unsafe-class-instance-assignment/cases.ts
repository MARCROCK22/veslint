class User {
  name = '';
}
class Admin extends User {
  level = 1;
}
class Point {
  constructor(public x: number, public y: number) {}
}
class Empty {}
class Box<T> {
  constructor(readonly value: T) {}
}
class NumberBox extends Box<number> {}
interface Named {
  name: string;
}
interface HasUser extends User {
  extra?: string;
}
abstract class Shape {
  abstract area(): number;
}
class Square extends Shape {
  area() {
    return 1;
  }
}
declare const named: Named;
declare const user: User;
declare const admin: Admin;
declare const maybe: User | undefined;
declare const either: Named | User;
declare const namedOrText: Named | string;
declare const anyValue: any;
declare const unknownValue: unknown;
declare const neverValue: never;
declare const extended: HasUser;
declare function takeUser(user: User, ...others: User[]): void;
declare function takeMany(users: User[], byName: Record<string, User>, map: Map<string, User>): void;
declare function takeGeneric<T extends User>(value: T): T;
declare function takeUnion(value: User | Point | null): void;
declare function takeNamedOr(value: User | Named): void;

// Variables, literals and names.
export const literal: User = { name: 'a' };
export const literalPoint: Point = { x: 1, y: 2 };
export const literalEmpty: Empty = {};
export const emptyFromNumber: Empty = 1;
export const emptyFromArray: Empty = [];
export const fromInterface: User = named;
export const fromClass: User = user;
export const fromDerived: User = admin;
export const fromExtended: User = extended;
export const fromEither: User = either;
export const fromAny: User = anyValue;
export const fromNever: User = neverValue;
export const toInterface: Named = user;
export const spread: User = { ...user };
export const generic: Box<number> = { value: 1 };
export const genericInstance: Box<User> = new Box(named);
export const genericLiteral: Box<User> = new Box({ name: 'a' });
export const derivedBox: Box<number> = new NumberBox(1);
export const structural: Shape = { area: () => 1 };
export const square: Shape = new Square();
export const date: Date = { ...new Date() } as Date;
export const inferred = { name: 'a' };

// Assignments and defaults.
let current: User = user;
current = { name: 'b' };
current = named;
current = maybe ?? { name: 'c' };
current ??= { name: 'd' };
current ||= named;
current &&= named;
current = admin || named;
const { picked = { name: 'e' } }: { picked?: User } = {};
function defaults(a: User = { name: 'f' }, b: User = user, { c }: { c: User } = { c: { name: 'g' } }) {
  return [a, b, c];
}

// Calls and constructions.
takeUser({ name: 'h' }, named, user, { name: 'i' });
takeUser(...[named]);
takeMany([{ name: 'j' }, named, user], { a: { name: 'k' }, b: named }, new Map([['l', named]]));
takeGeneric({ name: 'm' });
takeGeneric(named);
takeGeneric<User>(named);
takeUnion({ name: 'n' });
takeUnion({ x: 1, y: 2 });
takeUnion(null);
takeNamedOr({ name: 'o' });
new Box<User>({ name: 'p' });
new Box<User>(named);
new Set<User>([named]);

// Returns, yields and functions.
function returned(): User {
  return { name: 'q' };
}
async function awaited(): Promise<User> {
  return { name: 'r' };
}
async function awaitedName(): Promise<User> {
  return named;
}
function* generated(): Generator<User, User, void> {
  yield { name: 's' };
  yield named;
  yield* [named];
  return named;
}
const arrow = (): User => ({ name: 't' });
const arrowName = (): User => named;
const callback: () => User = () => named;
const block: () => User = () => {
  return { name: 'u' };
};

// Conditions, sequences and assertions.
const conditional: User = Math.random() > 0.5 ? { name: 'v' } : named;
const nestedConditional: User = Math.random() > 0.5 ? (Math.random() > 0.5 ? user : named) : { name: 'w' };
const logical: User = maybe || named;
const sequence: User = (user, named);
const asserted = { name: 'x' } as User;
const assertedName = <User>named;
const satisfied = named satisfies User;
const twice = named as unknown as User;
const parenthesized: User = (named);
const nonNull: User = maybe!;
const constant: User = { name: 'y' } as const;

// Members, collections and unions.
const holder: { user: User; users: User[]; method(): User } = {
  user: { name: 'z' },
  users: [named, { name: 'A' }],
  method: () => named,
};
const shorthand: { named: User } = { named };
class Holder {
  user: User = { name: 'B' };
  static fallback: User = named;
  #hidden: User = named;
  accessor current: User = named;
  readonly list: readonly User[] = [named];
  optional?: User = undefined;
  get hidden(): User {
    return this.#hidden;
  }
}
const tuple: [User, number] = [named, 1];
const names: Named[] = [named];
const users: User[] = names;
const readonlyUsers: readonly User[] = names;
const promise: Promise<User> = Promise.resolve(named);
const map: Map<string, User> = new Map<string, Named>();
const record: Record<string, User> = {} as Record<string, Named>;
const indexed: { [key: number]: User } = names;
const partial: Partial<User> = { name: 'C' };
const picked2: Pick<User, 'name'> = named;
const intersection: User & { extra: string } = { name: 'D', extra: 'E' };
const intersectionSource: User = named as Named & { extra: string };
const unionTarget: User | string = namedOrText;
const unionLiteral: User | Named = { name: 'F' };
const unionOfClasses: User | Admin = named;
const unknownTarget: unknown = named;
const fromUnknown: User = unknownValue as User;

// Classes of the standard library.
const error: Error = { name: 'E', message: 'm' };
const url: URL = { ...new URL('https://a.b') } as unknown as URL;
const dates: Date[] = [new Date()];
const bytes: Uint8Array = new Uint8Array(1);

// Generics.
class Repository<T extends User> {
  items: T[] = [];
  add(item: T) {
    this.items.push(item);
    this.items = [item];
  }
  first(): User {
    return this.items[0];
  }
}
function constrained<T extends Named, U extends User>(t: T, u: U): User[] {
  const a: User = t;
  const b: User = u;
  return [a, b, t, u];
}
new Repository<User>().add(named);
interface Tree {
  children: Tree[];
  owner: User;
}
class Node2 {
  children: Node2[] = [];
}
const tree: Tree = { children: [{ children: [], owner: named }], owner: { name: 'G' } };
const nodes: Node2 = { children: [{ children: [] }] };
const missing: NotDeclared = named;
export {
  anyValue, arrow, arrowName, asserted, assertedName, awaited, awaitedName, block, bytes, callback, conditional, constant,
  constrained, current, dates, defaults, error, fromUnknown, generated, Holder, holder, indexed, intersection,
  intersectionSource, logical, map, missing, names, nestedConditional, nodes, nonNull, parenthesized, partial, picked,
  picked2, promise, readonlyUsers, record, returned, satisfied, sequence, shorthand, tree, tuple, twice, unionLiteral,
  unionOfClasses, unionTarget, unknownTarget, url, users,
};

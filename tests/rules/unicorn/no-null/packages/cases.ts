import { either, generic, type Node, node, type Nullable, optional, overloaded, Receiver, required, rest } from 'nullable';
import * as all from 'nullable';

required(null);
required((null));
required(null as null);
required?.(null);
all.required(null);
optional(null);
either(null);
generic(null);
generic<Nullable>(null);
overloaded(null);
rest(null);
rest('a', null);
rest(...['a'], null);
const alias = required;
alias(null);
const own = (value: Nullable) => {};
own(null);
new Receiver(null);
new Receiver('a').value = null;
Receiver.create(null, null);
node.parent = null;
node['parent'] = null;
node.next = null;
node.name = null;
node.parent!.parent = null;
node.method(null);
declare const maybe: Node | undefined;
maybe?.method(null);
interface Extended extends Node { extra: Nullable }
declare const extended: Extended;
extended.extra = null;
extended.parent = null;
declare const union: Node | { parent: Nullable };
union.parent = null;
declare const both: typeof required | typeof own;
both(null);

declare module 'nullable' { interface Node { augmented: Nullable; name: string } }
node.augmented = null;

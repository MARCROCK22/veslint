export {};
declare const map: Map<string, any>;
declare const key: string;
declare const object: any;
declare function create(value?: unknown): any;

map.getOrInsert(key, create());
map.getOrInsert(key, create(key));
map.getOrInsert(key, create(object));
map.getOrInsert(key, create(key as string));
map.getOrInsert(key, create?.(key));
map.getOrInsert(key, object.create(key));
map.getOrInsert(key, create(...key));
map.getOrInsert(key!, create(key));
map.getOrInsert(key, (create()));
map.getOrInsert('é😀', new Date());
map.getOrInsert(key, {a: create()});
map.getOrInsert(key, {a: create()} as object);
map.getOrInsert(key, (create(), 1));
map.getOrInsert(key, [create()],);
map.getOrInsert(key, `a${create()}`);
map.getOrInsert(key, String.raw`a`);
map.getOrInsert(key, import('node:fs'));
map.getOrInsert(key, object.a = 1);
map.getOrInsert(key, object.a++);
map.getOrInsert(key, delete object.a);
map.getOrInsert(key, void create());
map.getOrInsert(key, typeof object);
map.getOrInsert(key, object.a);
map.getOrInsert(key, () => create());
map.getOrInsert(key, function () { create(); });
map.getOrInsert(key, class { a = create(); });
map.getOrInsert(key, class { static a = create(); });
map.getOrInsert(key, class { [create()] = 1; });
map.getOrInsert(key, class { [create()]() {} });
map.getOrInsert(key, class { a = 1; static { create(); } });
map.getOrInsert(key, class extends create() {});
map.getOrInsert(key, class { a = class { [create()] = 1; }; });
map.getOrInsert(key, class { [class { [create()] = 1; }.name] = 1; });
map.getOrInsert(key, eval('1'));
map.getOrInsert(key, [eval('1')]);
map.getOrInsert(key, () => eval('1'));
map.getOrInsert(key, /* a */ create());
map.getOrInsert(key, (/* a */ create()));
map.getOrInsert(key, create(/* a */));
map.getOrInsert(key, create() as string);
map.getOrInsert(key, create()!);
map.getOrInsert(key, <string>create());
map?.getOrInsert(key, create());
map.getOrInsert?.(key, create());
map['getOrInsert'](key, create());
map.getOrInsert(key);
map.getOrInsert(key, create(), 1);
map.getOrInsert(...[key, create()] as const);
map.getOrInsert(key, map.getOrInsert('b', create()));
map.getOrInsert('a', create()).getOrInsert('b', create('b'));
for (const a = map.getOrInsert(key, create('b' in object)); ;) break;
class Holder {
	#map = new Map<string, any>();
	#getOrInsert(a: string, b: any) {}
	run() {
		this.#map.getOrInsert(key, create(this));
		this.#getOrInsert(key, create(this));
	}
}
async function wait() {
	map.getOrInsert(key, await create());
	map.getOrInsert(key, async () => await create());
	map.getOrInsert(key, [create(), await object]);
}
function* generate(): any {
	map.getOrInsert(key, yield);
	map.getOrInsert(key, [yield create()]);
}

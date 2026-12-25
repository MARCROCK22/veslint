export {};
declare const map: Map<string, number>;
declare const key: string;
declare function use(...values: unknown[]): void;

if (map.has(key)) {
	const value = map.get(key);
	use(value);
}

if (map.has('é😀')) {
	const value = map.get('é😀')!;
	use(value);
} else {
	use();
}

use(); if (map.has(key)) { const value = map.get(key); use(value); }

function inFunction(map: ReadonlyMap<string, number | null>, weak: WeakMap<object, string>, object: object) {
	if (map.has(key)) {
		const entry = map.get(key);
		use(entry);
	}
	if (map.has(key)) {
		const entry = map.get(key)!;
		use(entry);
	}
	if (weak.has(object)) {
		const entry = weak.get(object); // after
		use(entry);
	}
	if (weak.has(object)) {
		const entry = weak.get(object);

		use(entry);
	}
	if (weak.has(object)) { const entry = weak.get(object); /* after */ use(entry); }
	if (weak.has(object)) {
		const entry =
			weak.get(object);
		use(entry);
	}
	// before
	if (weak.has(object)) {
		const entry = weak.get(object);
		use(entry);
	}
	if (weak.has(/* inside */ object)) {
		const entry = weak.get(object);
		use(entry);
	}
	if (weak.has(object)) {
		const entry = weak.get(/* inside */ object);
		use(entry);
	}
}

function names(undefined: unknown) {
	if (map.has(key)) {
		const map2 = map.get(key), other = 1;
		use(map2, other);
	}
	if (map.has(key)) {
		const taken = map.get(key);
		use(taken, undefined);
	}
	if (map.has(key)) {
		const free = map.get(key);
		use(free, undefined);
	}
	const taken = 1;
}

function statements() {
	if (map.has(key)) {
		const directive = map.get(key);
		'use strict';
	}
	use()
	if (map.has(key)) {
		const semicolon = map.get(key)
		;[1].map(use);
		use(semicolon);
	}
	if (map.has(key)) {
		const only = map.get(key);
	}
	if (map.has(key)) {
		let mutable = map.get(key);
		use(mutable);
	}
	if (map.has(key)) {
		const typed: number | undefined = map.get(key);
		use(typed);
	}
	if (map.has(key)) {
		const {toFixed} = map.get(key)!;
		use(toFixed);
	}
	if (map.has(key)) use(map.get(key));
	if (!map.has(key)) {
		const missing = map.get(key);
		use(missing);
	}
	if (key) {
		use();
	} else if (map.has(key)) {
		const other = map.get(key);
		use(other);
	}
	for (;;) if (map.has(key)) {
		const loop = map.get(key);
		use(loop);
	}
	label: if (map.has(key)) {
		const labelled = map.get(key);
		use(labelled);
	}
	switch (key) {
		case 'a':
			if (map.has(key)) {
				const inCase = map.get(key);
				use(inCase);
			}
	}
	{
		if (map.has(key)) {
			const inBlock = map.get(key);
			use(inBlock);
		}
	}
}

function values<T, U extends number, V extends string | null>(
	anys: Map<string, any>, maybes: Map<string, number | undefined>, unknowns: Map<string, unknown>,
	generic: Map<string, T>, numbers: Map<string, U>, nulls: Map<string, V>, nonNull: Map<string, NonNullable<T>>,
	both: Map<string, number> | Map<string, string>, branded: Map<string, number> & {brand: 1},
	nevers: Map<string, never>, objects: Map<string, {}>, voids: Map<string, void>, wide: Map<string, T | 1>,
) {
	if (anys.has(key)) { const value = anys.get(key); use(value); }
	if (maybes.has(key)) { const value = maybes.get(key); use(value); }
	if (unknowns.has(key)) { const value = unknowns.get(key); use(value); }
	if (generic.has(key)) { const value = generic.get(key); use(value); }
	if (numbers.has(key)) { const value = numbers.get(key); use(value); }
	if (nulls.has(key)) { const value = nulls.get(key); use(value); }
	if (nulls.has(key)) { const value = nulls.get(key)!; use(value); }
	if (nonNull.has(key)) { const value = nonNull.get(key); use(value); }
	if (both.has(key)) { const value = both.get(key); use(value); }
	if (branded.has(key)) { const value = branded.get(key); use(value); }
	if (nevers.has(key)) { const value = nevers.get(key); use(value); }
	if (objects.has(key)) { const value = objects.get(key); use(value); }
	if (voids.has(key)) { const value = voids.get(key); use(value); }
	if (wide.has(key)) { const value = wide.get(key); use(value); }
}

function keys(object: {key: string}) {
	if (map.has(object.key)) { const value = map.get(object.key); use(value); }
	if (map.has(key.trim())) { const value = map.get(key.trim()); use(value); }
	if (map.has(`a`)) { const value = map.get('a'); use(value); }
	if (map.has(key as string)) { const value = map.get(key); use(value); }
	if (map.has(key)) { const value = map.get(key as string); use(value); }
	if (map.has(key)) { const value = map.get(key!); use(value); }
	if (map.has('a')) { const value = map.get('b'); use(value); }
	if ((map).has((key))) { const value = (map).get((key)); use(value); }
	if (map!.has(key)) { const value = map.get(key); use(value); }
	if (map?.has(key)) { const value = map?.get(key); use(value); }
}

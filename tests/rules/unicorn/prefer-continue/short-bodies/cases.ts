declare const a: boolean, b: boolean;
declare function f(...values: unknown[]): number;
declare const list: number[];
for (const item of list) {
	if (item) continue;
	f(item);
}
for (const item of list) {
	if (!item) {
		continue;
	}

	f('ñ😀');
}
for (const item of list) {
	if (!(item && a)) continue;
	f(item);
}
for (const item of list) {
	if (item && a) continue;
	f(
		item,
			1,
	);
}
for (const item of list) {
	f(item);
	if (item as unknown) continue;
	f(item);
}
for (const item of list) {
	if (item) continue;
	const value = item;
}
for (const item of list) {
	if (item) continue;
	var value = item;
}
for (const item of list) {
	if (item) continue;
	label: function inner() {}
}
for (const item of list) {
	if (item) continue;
	f(`a
b`);
}
for (const item of list) {
	if (item) continue; // comment
	f(item);
}
for (const item of list) {
	if (item) continue;
	f(item); // comment
}
for (const item of list) {
	if (item) continue;
	else f(item);
}
for (const item of list) {
	if (item) continue;
	else {
		f(item);
	}
}
for (const item of list) {
	if (item) {
		continue;
	} else if (a) {
		f(item);
	}
}
for (const item of list) {
	if (item) continue;
	else { f(item); }
	f();
}
for (const item of list) {
	if (item) continue;
	if (a) continue;
	f(item);
}
for (const item of list) {
	if (item) continue;
	;
	if (a) continue;
	f(item);
}
for (const item of list) {
	if (item) continue;
	f(item);
	f(item);
}
for (const item of list) {
	if (item) continue;
	f(item);;
}
for (const item of list) {
	if (item) continue;
}
outer: for (const item of list) {
	if (item) continue outer;
	f(item);
}
for (const item of list) {
	if (item) continue;
	if (a) {
		f(item);
		f(item);
	}
}
for (const item of list) {
	if (item) continue;
	if (a) {
		f(item);
	}
}
for (const item of list) {
	if (await Promise.resolve(item)) continue;
	f(item);
}
for (const item of list) {
	if (item === 1) continue;
	enum E { A }
}
while (a) { if (b) continue; f(); }
export {};

declare const a: boolean;
declare function f(...values: unknown[]): number;
declare const list: number[];
for (const item of list) {
	if (item) continue;
	f(item);

	if (a) {
		f(item);
	}
	f(item)
}
for (const item of list) {
	if (item) continue;
	f(item);
	f(item);
	f(item);
	f(item);
}
for (const item of list) {
	if (item) {
		continue;
	} else {
		f(item);
		// comment
		f(item);
	}
}
for (const item of list) {
	if (item) {
		continue;
	} else {
		f(item);
		f(item);
	}
}

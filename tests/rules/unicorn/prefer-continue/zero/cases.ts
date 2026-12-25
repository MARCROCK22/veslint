declare const a: boolean;
declare function f(...values: unknown[]): number;
declare const list: number[];
for (const item of list) {
	if (item) f(item);
}
for (const item of list) {
	if (item)
		f(item);
}
for (const item of list) {
	if (item)
		f(
			item,
		);
}
for (const item of list) {
	if (item) {
		f(item);
	}
}
for (const item of list) {
	if (item) {
	}
}
for (const item of list) {
	if (item);
}
for (const item of list) {
	if (item < 1) f(item)
}
for (const item of list) { if (item) f(item); }
for (const item of list) {
	if (item) if (a) f(item);
}
for (const item of list) {
	if (item) continue;
	f(item);
}

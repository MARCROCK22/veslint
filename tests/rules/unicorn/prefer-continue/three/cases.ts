declare function f(...values: unknown[]): number;
declare const list: number[];
for (const item of list) {
	if (item) {
		f(item);
		f(item);
		f(item);
	}
}
for (const item of list) {
	if (item) {
		f(item);
		f(item);;
		f(item);
		f(item);
	}
}

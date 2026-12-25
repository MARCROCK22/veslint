declare const a: boolean;
for (const item of [1, 2]) {
	if (a) {
		console.log(item);
		continue;
	}
}
for (const item of [1, 2]) {
	console.log(item); continue;
}

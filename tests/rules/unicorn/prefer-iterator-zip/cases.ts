export {};
declare const names: string[];
declare const scores: readonly number[];
declare const children: number[];
declare const data: number[];
declare const news: Uint8Array;
declare const typed: Uint8Array;
declare const text: string;
declare const like: ArrayLike<number>;
declare function save(...values: unknown[]): any;

for (let i = 0; i < Math.min(names.length, scores.length); i++) { save(names[i], scores[i]); }
for (let i = 0; i < Math.min(names.length, scores.length, typed.length); ++i) {
	save('é😀', names[i], scores[i], typed[i], names[i]);
}
for (let i = 0; Math.min(names.length, scores.length) > i; i += 1) { save(names[i]!, scores[i] as number); }
for (let i = 0; i < names.length && scores.length > i; i = i + 1) { save(names[i], scores[i]); }
for (let i: number = 0; i < names.length && (i < scores.length && i < data.length); i++) {
	save(names[i], scores[i], data[i]);
}
for (let i = 0, length = Math.min(children.length, news.length); i < length; i++) {
	save(children[i], news[i]);
}
const length = Math.min(names.length, scores.length);
for (let i = 0; i < length; i++) { save(names[i], scores[i]); }
let length2: number = Math.min(names.length, scores.length); for (let i = 0; length2 > i; i++) {
	const name = names[i];
	if (typeof(names)[i] === 'a') save(scores[i], name);
}
const length3 = Math.min(names.length, scores.length); // comment
for (let i = 0; i < length3; i++) { save(names[i], scores[i]); }
for (let i = 0 /* a */; i < Math.min(names.length, scores.length); i++) { save(names[i], scores[i]); }
for (let i = 0; i < Math.min(names.length, scores.length); i++) { save(names[/* a */ i], scores[i]); }
for (let i = 0; i < Math.min(names.length, scores.length); i++) { /* a */ save(names[i], scores[i]); }
for (let i = 0; i < Math.min(names.length, scores.length); i++) {
	for (const letter of names[i]) save(letter, scores[i]in names, names[i]as string);
	for (let j = 0; j < Math.min(data.length, scores.length); j++) { save(data[j], scores[j]); }
}
function parameters(classes: string[], Iterators: number[], element: number[], s: number[]) {
	for (let i = 0; i < Math.min(classes.length, Iterators.length, element.length, s.length); i++) {
		save(classes[i], Iterators[i], element[i], s[i]);
	}
}

// Other uses
const used = Math.min(names.length, scores.length);
for (let i = 0; i < used; i++) { save(names[i], scores[i]); }
save(used);
for (let i = 0; i < Math.min(names.length, scores.length); i++) { save(names[i]); }
for (let i = 0; i < Math.min(names.length, scores.length); i++) { save(names[i], scores[i], i); }
for (let i = 0; i < Math.min(names.length, scores.length); i++) { save(names[i], scores[i + 1]); }
for (let i = 0; i < Math.min(names.length, scores.length); i++) { save(names[i], scores?.[i]); }
for (let i = 0; i < Math.min(names.length, scores.length); i++) { save(names[i], scores[i], names); }
for (let i = 0; i < Math.min(names.length, scores.length); i++) { names[i] = String(scores[i]); }
for (let i = 0; i < Math.min(names.length, scores.length); i++) { (names[i] as any) = scores[i]; }
for (let i = 0; i < Math.min(names.length, scores.length); i++) { save(() => names[i], scores[i]); }
for (let i = 0; i < Math.min(names.length, scores.length); i++) { (names[i] as any)(scores[i]); }
for (let i = 0; i < Math.min(names.length, scores.length); i++) { save(names[i], scores[i]); type T = typeof names; }
for (let i = 0; i < Math.min(names.length, names.length); i++) { save(names[i]); }
for (let i = 0; i < Math.min(names.length, 5); i++) { save(names[i]); }
for (let i = 0; i < Math.min(names.length, scores.length); i++) save(names[i], scores[i]);
for (let i = 1; i < Math.min(names.length, scores.length); i++) { save(names[i], scores[i]); }
for (let i = 0; i <= Math.min(names.length, scores.length); i++) { save(names[i], scores[i]); }
for (var i = 0; i < Math.min(names.length, scores.length); i++) { save(names[i], scores[i]); }
for (let i = 0; i < Math.min(names.length, text.length); i++) { save(names[i], text[i]); }
for (let i = 0; i < Math.min(names.length, like.length); i++) { save(names[i], like[i]); }
for (;;) { break; }

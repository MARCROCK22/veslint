declare const chunks: number[][];
declare const more: number[];
export {};

// Reported.
let first: number[] = [];
for (const chunk of chunks) {
	first = first.concat(chunk);
}

var second: number[] = [];
for (let index = 0; index < chunks.length; index++) second = second.concat(chunks[index], more);

let third: number[] = [];
let at = 0;
while (at < 3) {
	if (at > 1) {
		third = (third.concat(chunks[at]));
	}
	at++;
}

let fourth: number[] = [];
do {
	fourth = fourth.concat(more) as number[];
} while (fourth.length < 10);

let fifth: number[] = [];
for (const key in chunks) {
	fifth = (fifth as number[]).concat(/* comment */ chunks[Number(key)]);
}

function inside() {
	let ñandú: string[] = [];
	for (const _ of chunks) {
		ñandú = ñandú.concat('é', '😀');
	}

	return ñandú;
}

// Not reported.
let filled: number[] = [1];
for (const chunk of chunks) {
	filled = filled.concat(chunk);
}

let outside: number[] = [];
outside = outside.concat(more);

let other: number[] = [];
for (const chunk of chunks) {
	other = more.concat(chunk);
}

for (const chunk of chunks) {
	let local: number[] = [];
	local = local.concat(chunk);
	more.push(...local);
}

let text = '';
for (const chunk of chunks) {
	text = text.concat(String(chunk));
}

let optional: number[] = [];
for (const chunk of chunks) {
	optional = optional?.concat(chunk);
	optional = optional['concat'](chunk);
	optional = optional.concat();
	optional += optional.concat(chunk) as unknown as string;
}

let callback: number[] = [];
for (const chunk of chunks) {
	setTimeout(() => {
		callback = callback.concat(chunk);
	});
}
inside();

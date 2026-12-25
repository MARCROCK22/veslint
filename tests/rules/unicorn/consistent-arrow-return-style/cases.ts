declare function call(...values: unknown[]): number;
declare const condition: boolean;

// Reported: an explicit return.
export const object = () => ({
	a: 1,
});
export const wrapped = () => (
	condition
);
export const lines = (value: number) =>
	call(value);
export const chain = () => call(1)
	.toFixed();
export const conditional = () => condition
	? 1
	: 2;
export const asserted = () => ({
	a: 1,
} as Record<string, number>);
call(() => call(
	1,

	2,
), 3);
	export const indented = async <T,>(value: T): Promise<unknown> => [
		value,
	];
export const objectOnNextLine = () =>
	({ a: 1 });
export const curried = () => () => ({
	a: 1,
});
export const parentheses = () => ((
	condition
));

// Without a fix: a text of several lines, or a comment.
export const template = () => `first
second`;
export const inside = () => call(`first
second`);
export const continued = () => 'first \
second';
export const commented = () => ({
	// Why.
	a: 1,
});
// With one: the text does not start on the line of the arrow.
export const templateOnNextLine = () =>
	`first
second`;

// Reported: an implicit return.
export const short = () => {
	return 1;
};
export const shortObject = () => { return { a: 1 }; };
export const shortSequence = () => {
	return (condition, 1);
};
export const shortAssignment = (target: { a: number }) => {
	return (target.a = 1);
};
export const shortPrototype = () => {
	return {}.toString();
};
export const shortParentheses = async () => {
	return ((1));
};
for (const method = () => { return 'a' in {}; }; ; ) {
	method();
}
call(() => { return 1; });
// Without a fix: a comment, or a token that would go on with the expression.
export const shortComment = () => {
	// Why.
	return 1;
};
export const next = () => { return 1; }
[1].map(call)
export const nextTemplate = () => { return 1; }
`text`.trim()
export const nextRegex = () => { return 1; }
/a/.test('a')

// Not reported.
export const single = () => 1;
export const empty = () => {};
export const nothing = () => {
	return;
};
export const two = () => {
	call();
	return 1;
};
export const already = () => {
	return {
		a: 1,
	};
};
export const parametersOnTwoLines = (
	first: number,
	second: number,
) => first + second;
export function declaration() {
	return 1;
}
export const nested = () => call(
	() => {
		return nothing;
	},
);

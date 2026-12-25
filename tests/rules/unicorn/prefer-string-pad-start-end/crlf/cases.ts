declare const text: string;
export const a = ['0'.repeat(5 - text.length)
	+ text, (
	text + '0'.repeat(5)
).slice(0, 5)];

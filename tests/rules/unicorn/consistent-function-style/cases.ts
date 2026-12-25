declare const items: { id: number }[];

// Not reported: every role is ignored by default.
export const parse = (value: string): string => value;
export default function parseDefault(value: string): string {
	return value;
}
items.map(function (item) {
	return item.id;
});

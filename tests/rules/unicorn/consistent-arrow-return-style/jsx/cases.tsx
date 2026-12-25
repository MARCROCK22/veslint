declare function call(...values: unknown[]): void;
declare namespace JSX {
	interface IntrinsicElements {
		[name: string]: unknown;
	}
}

// Without a fix: the text of the element has several lines.
export const element = () => <div>
	text
</div>;
export const parentheses = () => (
	<div>
		<span title="a" />
	</div>
);
// With one.
export const attributes = () => <div
	title="a"
/>;
export const attributeLines = () => <div title="a
b" />;
export const onNextLine = () =>
	<div>
		text
	</div>;
export const short = () => {
	return <div>text</div>;
};
export const last = () => { return 1 }
<div />;

declare namespace JSX {
	interface IntrinsicElements {
		[name: string]: unknown;
	}
	type Element = object;
}
const completed = true;
const isElement = <div />;
const isFragment = <></>;
const hidden = true;
export function View({ open }: { open: boolean }) {
	const visible = open === true;
	return (
		<div hidden={hidden} data-visible={visible} onClick={(active: boolean) => active}>
			{completed && visible}
		</div>
	);
}

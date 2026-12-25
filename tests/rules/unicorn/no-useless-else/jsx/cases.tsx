declare const a: boolean;
declare function f(...values: unknown[]): number;
function Component() {
	if (a) {
		return null;
	} else {
		return (
			<div title="a">
				text ñ
				<b>{f()}</b>
			</div>
		);
	}
}
function MultilineAttribute() {
	if (a) {
		return null;
	} else {
		return (
			<div title="a
				b">
				text
			</div>
		);
	}
}
function Text() {
	if (a) return null;
	else return <div>
		text
	</div>;
}

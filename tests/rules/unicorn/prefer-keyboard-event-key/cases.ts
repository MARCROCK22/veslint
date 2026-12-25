declare const element: HTMLElement;
declare const anything: any;

// fixed
element.addEventListener('keydown', event => {
	if (event.keyCode === 13) {}
	if (event.which == 27) {}
	if (event.keyCode === 8) {}
	if (event.charCode === 65) {}
	if (event.charCode === 0x61) {}
	if (event.keyCode === 32) {}
	if (event.keyCode === 112) {}
	if (event.charCode === 112) {}
	if (event.charCode === 39) {}
	if (event.charCode === 92) {}
	if (event.charCode === 128512) {}
	if (event /* a */ . /* b */ keyCode === /* c */ 13) {}
});
element.addEventListener('keydown', function (event) {
	if (event.keyCode === 13) {}
}, true);

// suggested
element.addEventListener('keydown', event => {
	if (event.keyCode === 65) {}
	if (event.which === 48) {}
});
function typed(event: KeyboardEvent) {
	if (event.keyCode === 13) {}
	if (event.charCode === 65) {}
}
const arrow = (first: string, event: KeyboardEvent) => {
	if (event.keyCode === 13) {}
};
class Handler {
	handle(event: KeyboardEvent) {
		if (event.which === 27) {}
	}
}
function react(event: React.KeyboardEvent) {
	if (event.keyCode === 13) {}
}

// reported alone
element.addEventListener('keydown', event => {
	event.keyCode;
	anything(event.which);
	if (event.keyCode !== 13) {}
	if (13 === event.keyCode) {}
	if (event.keyCode === 13 && anything) {}
	if (event.keyCode === 9999) {}
	if (event.keyCode === 97) {}
	if (event.keyCode === 1.5) {}
	if (event.charCode === -1) {}
	if (event.keyCode > 13) {}
	while (event.keyCode === 13) {}
	const { keyCode } = event;
	const { which: code, charCode = 1 } = event;
	function inner() {
		return event.keyCode;
	}
});
element.addEventListener('keydown', ({ keyCode, which: code }) => {});
element.addEventListener('keydown', ({ keyCode = 13, ...rest }) => {});
function destructured({ keyCode }: KeyboardEvent) {}
element.addEventListener('keydown', event => {
	element.addEventListener('keyup', inner => {
		event.keyCode;
		inner.keyCode;
	});
});

// not reported
element.addEventListener('keydown', event => {
	event.key;
	event['keyCode'];
	event.foo.keyCode;
	anything.keyCode;
	const { ['keyCode']: a } = event;
	const { b: { keyCode } } = event as any;
	const { which } = anything;
	const keyCode2 = { keyCode: 13 };
	event?.detail.which;
});
element.addEventListener('keydown', () => {
	anything.keyCode;
});
element.addEventListener?.('keydown', event => {
	event.keyCode;
});
element.addEventListener('click', (event: MouseEvent) => {
	event.which;
});
element.addEventListener('keydown', function (this: any, event) {
	event.keyCode;
});
function untyped(event: any) {
	event.keyCode;
}
function mouse(event: MouseEvent) {
	event.which;
}
element.removeEventListener('keydown', event => {
	event.keyCode;
});

declare namespace React {
	type KeyboardEvent = globalThis.KeyboardEvent;
}
export { arrow, destructured, Handler, mouse, react, typed, untyped };

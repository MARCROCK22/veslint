declare namespace JSX {
	interface IntrinsicElements {
		input: any;
	}
}
declare const anything: any;

// suggested
export const a = <input onKeyDown={event => { if (event.keyCode === 13) {} }} />;
export const b = <input onKeyUp={function (event) { if (event.charCode === 65) {} }} />;

// reported alone
export const c = <input onKeyPress={event => { anything(event.which); }} />;
export const d = <input onKeyDown={({ keyCode }) => { anything(keyCode); }} />;

// not reported
export const e = <input onClick={event => { anything(event.keyCode); }} />;
export const f = <input onKeyDown={anything ? event => event.keyCode : undefined} />;
export const g = <input a:onKeyDown={event => event.keyCode} />;
export const h = <input>{event => event.keyCode}</input>;

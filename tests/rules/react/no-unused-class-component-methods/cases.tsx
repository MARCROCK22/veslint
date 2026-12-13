declare const React: any, createReactClass: any, x: any;

// Reported.
export class A extends React.Component {
	unused() {}
	field = 1;
	arrow = () => {};
	'quoted-name'() {}
	[`tpl`]() {}
	get getter() { return 1; }
	5() {}
	m() { this.assigned = 1; }
	render() { return <div>{this.used}{this['used-too']()}</div>; }
	used: any;
	'used-too'() {}
	[x]() {}
}
export class B extends React.Component { static create() { (this as any).inStatic(); } inStatic() {} render() { const { own } = this as any; return own; } own = 1; }
export const C = createReactClass({ unused() {}, used() {}, mixins: [], getInitialState() {}, render() { return this.used(); } });
export default class extends React.Component { noName() {} }
// Not reported.
export class D extends React.Component {
	static s = 1;
	state = {};
	constructor(props: any) { super(props); }
	componentDidMount() { const { a } = this; a(); }
	a() {}
	render() { return <div />; }
}
export class E { unused() {} }
export const F = class extends React.Component { unused() {} };

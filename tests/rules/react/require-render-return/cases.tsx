declare const React: any, createReactClass: any, a: any;

// Reported.
export class A extends React.Component { render() {} }
export class B extends React.PureComponent { render() { if (a) { return; } else { <b />; } } }
export class C extends React.Component { render = () => { <div />; }; }
export class D extends React.Component { render() { const f = () => { return <b />; }; f(); } }
export const E = createReactClass({ render: function () { <div />; } });
export const F = createReactClass({ render() {} });
// Not reported.
export class G extends React.Component { render() { return null; } }
export class H extends React.Component { render() { if (a) return <b />; } }
export class I extends React.Component { render() { switch (a) { case 1: return <b />; default: } } }
export class J extends React.Component { render = () => <div />; }
export class K extends React.Component { render() { throw new Error('x'); } }
export class L extends React.Component { static render() {} }
export class M { render() {} }
export const N = createReactClass({ render: () => <div /> });
export const O = class extends React.Component { render() { try { return 1; } finally { a(); } } };

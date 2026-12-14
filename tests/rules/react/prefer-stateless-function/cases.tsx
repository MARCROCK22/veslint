declare const React: any, x: any;

// Reported.
export class A extends React.Component { render() { return <div>{this.props.a}</div>; } }
export class B extends React.PureComponent { render() { return <div />; } }
export class C extends React.Component { static propTypes = {}; static displayName = 'C'; render() { const { props } = this; return <div>{props.a}</div>; } }
export class D extends React.Component { constructor(props: any) { super(props); } render() { return <div>{this['props'].a}</div>; } }
export const E = class extends React.Component { render = () => <div />; };
// Not reported.
export class F extends React.Component { render() { return <div>{this.state.a}</div>; } }
export class G extends React.Component { m() {} render() { return <div />; } }
export class H extends React.Component { render() { return <div ref="a" />; } }
export class I extends React.Component { render() { const { state } = this; return <div>{state}</div>; } }
export class J extends React.Component { constructor(props: any) { super(props); x(); } render() { return <div />; } }
export class K extends React.Component { render() { if (x) return undefined; return <div />; } }
@x
export class L extends React.Component { render() { return <div />; } }
export class M extends React.Component { static getDerivedStateFromProps() {} render() { return <div />; } }

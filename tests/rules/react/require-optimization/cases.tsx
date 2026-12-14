declare const React: any, createReactClass: any, PureRenderMixin: any, deco: any, reactMixin: any;

// Reported.
export class A extends React.Component { render() { return <div />; } }
export const B = createReactClass({ render() { return <div />; } });
export const C = (props: any) => <div>{props.a}</div>;
export function D() { return <div />; }
@deco
export class E extends React.Component {}
// Not reported.
export class F extends React.PureComponent { render() { return <div />; } }
export class G extends React.Component { shouldComponentUpdate() { return true; } }
export class H extends React.Component { shouldComponentUpdate = () => true; }
@reactMixin.decorate(PureRenderMixin)
export class I extends React.Component {}
export const J = createReactClass({ mixins: [PureRenderMixin], render() { return <div />; } });
export const K = createReactClass({ shouldComponentUpdate() { return false; } });
export class L { render() { return 1; } }

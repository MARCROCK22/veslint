declare const React: any, createReactClass: any, x: any, hoc: any, module: any;

// Reported.
export const A = React.memo(() => <div />);
export const B = React.forwardRef((props: any, ref: any) => <div ref={ref} {...props} />);
export default () => <div />;
export const c = { d: { e: () => <div /> } };
export const F = hoc(() => <div />);
module.exports = () => <div />;
export const G = () => () => <div />;
// Not reported.
export class H extends React.Component { render() { return <div />; } }
export const I = createReactClass({ render() { return <div />; } });
export const J = React.memo(function J() { return <div />; });
export const K = () => <div />;
K.displayName = 'K';
export const L = React.memo(React.forwardRef(function L() { return <div />; }));
export function M() { return <div />; }
export const n = x.map((y: any) => <b key={y} />);
export const O = { P() { return <div />; } };

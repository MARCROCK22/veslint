declare const React: any, createReactClass: any;

// Reported, but for the first one.
export function A() { return <div />; }
export class B extends React.Component { render() { return <div />; } }
export const C = createReactClass({ render() { return <div />; } });
export const D = () => <div />;
export const E = React.memo(() => <div />);
export const F = React.memo(React.forwardRef((props: any, ref: any) => <div ref={ref} {...props} />));
export const G = { H() { return <div />; } };
export function notOne() { return 1; }

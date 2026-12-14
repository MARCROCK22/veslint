declare const React: any, createReactClass: any;

export class A extends React.Component { render() { return <div />; } }
export class B extends React.Component { static displayName = 'B'; render() { return <div />; } }
export const C = createReactClass({ render() { return <div />; } });
export const D = createReactClass({ displayName: 'D', render() { return <div />; } });
export function E() { return <div />; }
export function F() { return <div />; }
F.displayName = 'F';
export const G = () => <div />;
export const H = { I() { return <div />; } };

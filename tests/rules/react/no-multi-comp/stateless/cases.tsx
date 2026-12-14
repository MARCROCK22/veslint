declare const React: any;

export function A() { return <div />; }
export class B extends React.Component { render() { return <div />; } }
export const C = () => <div />;
export const D = React.memo(() => <div />);
export class E extends React.Component { render() { return <div />; } }

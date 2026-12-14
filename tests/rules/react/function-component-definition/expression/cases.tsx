export function A(props: any) { return <div>{props.a}</div>; }
export const B = () => <div />;
export const C = function () { return <div />; };
export function wrap() { return (props: any) => <div>{props.a}</div>; }
export function wrap2() { return <T,>(props: T) => { return <div>{String(props)}</div>; }; }

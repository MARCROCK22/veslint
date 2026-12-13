declare const x: any;

export function A(props: any) { return <div>{props.a}</div>; }
export const B = function <T>(props: { t: T }): any { return <div>{props.t}</div>; };
export const C = function (this: any) { return <div>{this}</div>; };
function D<T extends string>(a: T) { return <div>{a}</div>; }
export function wrap() { return function (props: any) { return <div>{props.a}</div>; }; }
export const E = () => <div />;
export async function F() { await x; return <div />; }
export default function G() { return <div />; }
export { D };

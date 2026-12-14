declare const React: any, x: any;

// Reported, with a fix where there is one.
export const A = (props: any) => <div>{props.a}</div>;
export const B = function (props: any) { return <div>{props.a}</div>; };
export const C = <T,>(props: { t: T }): any => { return <div>{props.t}</div>; };
let D = () => <div />;
const E = async () => { await x; return <div />; };
const F: any = (props: any) => <div {...props} />, G = 1;
export function wrap() { return () => <div />; }
export const H = ({ a }: any) => (
	<div>{a}</div>
);
// Not reported.
export function I(props: any) { return <div>{props.a}</div>; }
export function wrap2() { return function (props: any) { return <div>{props.a}</div>; }; }
export class J extends React.Component { render = () => <div />; }
export const k = { L: () => <div /> };
export const M = React.memo(function M() { return <div />; });
export { D, E, F, G };

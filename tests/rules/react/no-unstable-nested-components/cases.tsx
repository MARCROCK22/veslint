declare const React: any, createReactClass: any, Comp: any, x: any, list: any;

// Reported.
export function A() {
	const B = () => <div />;
	function C() { return <div />; }
	class D extends React.Component { render() { return <div />; } }
	const E = React.memo(() => <div />);
	const F = createReactClass({ render() { return <div />; } });
	const G = function () { return React.createElement('div'); };
	return <><B /><C /><D /><E /><F /><G /><Comp footer={() => <div />} Header={function () { return <div />; }} /></>;
}
export class H extends React.Component { render() { const I = () => <div />; return <I />; } }
export const J = React.memo(() => { const K = () => <div />; return <K />; });
export const L = () => <Comp config={{ M: () => <div /> }} />;
// Not reported.
export function N() {
	const item = x ? <div /> : null;
	const renderItem = () => 1;
	React.useEffect(() => () => {}, []);
	return <Comp renderHeader={() => <div />} render={() => <div />} onClick={() => 1}>{() => <div />}{item}{renderItem()}{list.map((i: any) => <b key={i} />)}</Comp>;
}
export const Outside = () => <div />;

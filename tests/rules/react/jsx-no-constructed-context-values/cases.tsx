declare const React: any, Ctx: any, Provider: any;
declare let x: any;

// Reported.
export function A() {
	const object = { a: 1 };
	const list = [1];
	const fn = () => {};
	function declared() {}
	const re = /x/;
	const made = new Map();
	const jsx = <b />;
	const cond = x ? { a: 1 } : x;
	const or = x || [];
	let alias = object;
	const cls = class {};
	return <>
		<Ctx.Provider value={{ a: 1 }} />
		<Ctx.Provider value={[]} />
		<Ctx.Provider value={object} />
		<Ctx.Provider value={list}><Ctx.Provider value={fn} /></Ctx.Provider>
		<Ctx.Provider value={declared} />
		<Ctx.Provider value={re} />
		<Ctx.Provider value={made} />
		<Ctx.Provider value={jsx} />
		<Ctx.Provider value={cond} />
		<Ctx.Provider value={or} />
		<Ctx.Provider value={alias} />
		<Ctx.Provider value={cls} />
		<Ctx.Provider value={(x = {})} />
	</>;
}
// Not reported.
const outside = {};
export function B(props: any) {
	const memo = React.useMemo(() => ({ a: 1 }), []);
	return <>
		<Ctx.Provider value={outside} />
		<Ctx.Provider value={memo} />
		<Ctx.Provider value={props} />
		<Ctx.Provider value="a" />
		<Ctx.Provider value />
		<Ctx.Provider other={{}} />
		<Ctx.Consumer value={{}} />
		<Provider value={{}} />
	</>;
}
export const value = <Ctx.Provider value={{}} />;

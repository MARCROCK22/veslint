import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Always() {
	const [state, setState] = useState(0);
	setState(1);
	return <p>{state}</p>;
}
export function Conditional({ a }: { a: number }) {
	const [state, setState] = useState(a);
	const [list, setList] = useState<number[]>([]);
	if (state !== a) {
		setState(a);
	}
	const add = () => {
		setList([...list, a]);
	};
	add();
	return <button onClick={add}>{state}</button>;
}
export function useStates(a: number) {
	const [, dispatch] = useReducer((s: number) => s, 0) as any;
	const [state, setState] = useState(0);
	const set = useCallback(() => setState(2), []);
	dispatch();
	set();
	const value = useMemo(() => {
		setState(a);
		return a;
	}, [a]);
	for (const x of [1]) setState(x);
	return [state, value];
}
export function Unbound(props: any) {
	const [state, set] = useState(0);
	const alias = set;
	alias(1);
	if (props.a) return null;
	set((x) => x + 1);
	return <p onClick={() => set(1)}>{state}</p>;
}
export function Fine() {
	const [state, setState] = useState(0);
	useEffect(() => call(() => setState(1)), []);
	// eslint-disable-next-line react-hooks/set-state-in-render
	setState(3);
	return <p>{state}</p>;
}

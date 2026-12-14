import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Effects({ a }: { a: number }) {
	const [state, setState] = useState(0);
	useEffect(() => {
		setState(a);
	}, [a]);
	useLayoutEffect(() => {
		if (a) setState(1);
	});
	React.useEffect(() => setState((x) => x + 1), []);
	const update = () => setState(2);
	useEffect(update, []);
	useEffect(() => {
		update();
	}, []);
	return <p>{state}</p>;
}
export function Later() {
	const [state, setState] = useState(0);
	const ref = useRef<HTMLElement>(null);
	useEffect(() => {
		const id = setTimeout(() => setState(1), 10);
		return () => clearTimeout(id);
	}, []);
	useEffect(() => {
		fetch('/').then(() => setState(2));
	}, []);
	useLayoutEffect(() => {
		setState(ref.current!.offsetWidth);
	}, []);
	useLayoutEffect(() => {
		const { height } = ref.current!.getBoundingClientRect();
		setState(height);
	}, []);
	useEffect(() => () => setState(3), []);
	return <p>{state}</p>;
}
export function useReduced() {
	const [state, dispatch] = useReducer((s: any) => s, 0) as any;
	useEffect(() => dispatch(), []);
	useEffect(() => {
		dispatch(1);
	}, []);
	const run = useCallback(() => dispatch(2), []);
	useEffect(() => run(), [run]);
	return state;
}
export function Disabled() {
	const [state, setState] = useState(0);
	useEffect(() => {
		// eslint-disable-next-line react-hooks/set-state-in-effect
		setState(1);
	}, []);
	return <p>{state}</p>;
}

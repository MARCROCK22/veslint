import React, { useCallback, useEffect, useImperativeHandle, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function useEffectEvent(callback: any): any;
declare function debounce(callback: any): any;
let outer = 1;

// Paths of members, with and without `?.`.
export function Paths({ p0, p1, 𠮷x, é }: any) {
	useEffect(() => { p0.foo; p0.foo.bar; p1.foo(); }, []);
	useEffect(() => { p0?.foo?.bar; p0?.foo.baz; }, []);
	useEffect(() => { p0?.foo; p0.foo; p1?.a?.b; }, [p0]);
	useEffect(() => { p0.a.b; }, [p0.a]);
	useEffect(() => { p0.a; }, [p0.a.b]);
	useEffect(() => { p0['a']; p0[p1]; p0!.b; (p0 as any).c; }, [p1]);
	useEffect(() => { 𠮷x; é; p1; p0; }, []);
	useEffect(() => { p0.foo = p1.bar; }, []);
	useEffect(() => { const t: typeof p0 = 1; type T = typeof p1; }, []);
	useEffect(() => { <p0.foo a={p1} />; }, []);
	useEffect(() => { ({ p0, k: p1 }); }, [p1, p0]);
	return null;
}

// What the list may have.
export function Lists(props: any) {
	const { a, b } = props;
	useEffect(() => { a; }, [a, a]);
	useEffect(() => { a; }, [a, b]);
	useMemo(() => { a; }, [a, b]);
	useCallback(() => { a; }, [b, outer, anything]);
	useEffect(() => { a; }, [a, outer, window]);
	useEffect(() => { a; }, [...b]);
	useEffect(() => { a; }, ['a', "b", 1, null, /x/]);
	useEffect(() => { a; }, [a(), b[0], b[a], !a, b?.()]);
	useEffect(() => { a; }, [a!, (a as any), b?.c, (b.c).d]);
	useEffect(() => { a; }, b);
	useEffect(() => { a; }, [a] as const);
	useEffect(() => { a; }, [] as any);
	useEffect(() => { a; }, undefined);
	useEffect(() => { a; }, null as any);
	useEffect(() => { a; b; }, [, ]);
	useEffect(() => { props.a; props.b; }, []);
	useEffect(() => { props.a(); }, []);
	useEffect(() => { props.a; fn(props); }, []);
	return null;
}
declare function fn(...values: any[]): any;

// What never changes.
export function Stable(this: any, props: any) {
	const [state, setState] = useState(0);
	const [reduced, dispatch] = useReducer(anything, 0);
	const [, setOther] = React.useState<any>(0);
	const ref = useRef<any>(null);
	const text = 'a', number = 1, nothing = null, yes = true, big = 1n;
	let changes = 1;
	const onEvent = useEffectEvent(() => props.a);
	function pure() { setState(1); ref.current; }
	function captures() { return props.b; }
	const arrow = () => dispatch(1);
	useEffect(() => { setState(1); dispatch(2); setOther(3); ref.current; text; number; nothing; }, []);
	useEffect(() => { yes; big; changes; }, []);
	useEffect(() => { onEvent(); }, [onEvent]);
	useEffect(() => { pure(); arrow(); }, []);
	useEffect(() => { captures(); }, []);
	useEffect(() => { setState, ref, text; }, [setState, ref, text]);
	useEffect(() => { ref.current; }, [ref.current]);
	return [state, reduced];
}

// The advice about the setter of a state.
export function Setters({ increment, onChange }: any) {
	const [count, setCount] = useState(0);
	const [step, setStep] = useState(0);
	const [𠮷s, setBig] = useState(0);
	useEffect(() => { setCount(count + 1); }, []);
	useEffect(() => { setCount(step); }, []);
	useEffect(() => { setCount(increment); }, []);
	useEffect(() => { setBig(𠮷s + 1); }, []);
	useEffect(() => { onChange(); }, []);
	useEffect(() => { setStep(1); });
	useEffect(() => { setStep(count); });
	useEffect(() => { () => setStep(1); });
	return null;
}

// Assignments and refs in the function that cleans.
export function Assignments({ p }: any) {
	let value: any, other: any;
	const ref = useRef<any>(null);
	const mine = useRef<any>(null);
	mine.current = 1;
	useEffect(() => { value = p; value = 2; [other = 1] = p; }, []);
	useEffect(() => { value++; }, []);
	useEffect(() => { for (value of p) {} }, []);
	useEffect(() => () => { ref.current.foo; mine.current; }, []);
	useEffect(() => { return function () { ref.current; }; });
	useLayoutEffect(() => { ref.current; }, []);
	return <div ref={ref} />;
}

// New values in each render.
export function Constructions({ p }: any) {
	const object = {};
	const list: any = [];
	const callback = () => p;
	const used = () => p;
	const either = p ? {} : null;
	const or = p || [];
	const element = <div />, fragment = <></>, date = new Date(), pattern = /x/, as = {} as any;
	let assigned = (outer = p);
	class Inner {}
	function declared() { return p; }
	useEffect(() => { object; list; callback; used; }, [object, list, callback, used]);
	useMemo(() => { either; or; element; fragment; }, [either, or, element, fragment]);
	React.useEffect(() => { date; pattern; as; assigned; Inner; declared; },
		[date, pattern, as, assigned, Inner, declared]);
	return <div onClick={used} title={list} ref={declared} />;
}

// What the callback may be.
export function Callbacks(props: any, ref: any) {
	const { a } = props;
	const given = () => { a; };
	const unknown = debounce(() => { a; });
	function named() { a; }
	useEffect();
	useEffect(given, []);
	useEffect(named, []);
	useEffect(unknown, []);
	useEffect(unknown, [unknown]);
	useEffect(unknown);
	useEffect(props, []);
	useEffect(debounce(() => { a; }), []);
	useEffect((() => { a; }) as any, []);
	useEffect(async () => { a; }, []);
	useEffect(function self() { self; a; }, []);
	useMemo(() => a);
	useCallback(() => a);
	useImperativeHandle(ref, () => ({ a }), []);
	useImperativeHandle(ref, () => ({ a }));
	useEffect((b = a) => { b; }, []);
	if (a) {
		const block = props.b;
		useEffect(() => { block; }, []);
	}
	return null;
}

useEffect(() => { outer; }, []);

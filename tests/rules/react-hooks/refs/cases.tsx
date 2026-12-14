import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Reads({ a }: { a: number }) {
	const ref = useRef<number>(0);
	const box = useRef<HTMLDivElement>(null);
	const current = ref.current;
	ref.current = a;
	const width = box.current?.offsetWidth ?? 0;
	return <div ref={box} data-x={ref.current}>{current}{width}</div>;
}
export function Passes({ inputRef }: { inputRef: { current: number } }) {
	const ref = useRef(0);
	call(ref);
	const value = call(ref.current);
	const get = () => ref.current;
	const own = get();
	const read = inputRef.current;
	useCustom(ref);
	return <p>{value}{own}{read}{[1].map(() => ref.current)}</p>;
}
function useCustom(ref: any) {
	return useMemo(() => ref.current, [ref]);
}

// Initialized once, and used later.
export function Lazy() {
	const ref = useRef<Map<string, number> | null>(null);
	if (ref.current === null) {
		ref.current = new Map();
	}
	const twice = useRef<number[] | null>(null);
	if (twice.current == null) {
		twice.current = [1];
		twice.current = [2];
	}
	const negated = useRef<any>(undefined);
	if (!negated.current) {
		negated.current = 1;
	}
	return <i />;
}
export function Events() {
	const ref = useRef(0);
	const onClick = useCallback(() => {
		ref.current++;
	}, []);
	useEffect(() => {
		ref.current = 1;
		return () => call(ref.current);
	}, []);
	useLayoutEffect(() => call(ref.current));
	return <button onClick={onClick} onFocus={() => call(ref.current)} />;
}
export function Object({ a }: any) {
	const refs = { a: useRef(1), b: useRef(2) };
	const { current } = refs.a;
	const same = refs.b.current === a;
	return <div ref={a.ref}>{current}{same}{a.ref.current}</div>;
}
export function Conditional({ a }: any) {
	const ref = useRef(null);
	const other = useRef(null);
	const chosen = a ? ref : other;
	if (chosen.current) return null;
	// eslint-disable-next-line react-hooks/refs
	return <p>{ref.current}</p>;
}

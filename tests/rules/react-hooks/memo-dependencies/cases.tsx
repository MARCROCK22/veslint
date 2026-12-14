import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Wrong({ a, b, c }: any) {
	const missing = useMemo(() => call(a, b), [a]);
	const extra = useMemo(() => call(a), [a, b]);
	const both = useCallback(() => call(a.x, c), [a.y, b]);
	const none = useMemo(() => [a.b.c, b], []);
	const outer = useMemo(() => call(a), [a, anything, call]);
	const repeated = useMemo(() => call(a), [a, a]);
	return <p onClick={both}>{missing}{extra}{none}{outer}{repeated}</p>;
}
export function Right({ a, b }: any) {
	const ref = useRef(0);
	const [state, setState] = useState(0);
	const one = useMemo(() => call(a.x), [a.x]);
	const wider = useMemo(() => call(a.x), [a]);
	const stable = useCallback(() => {
		ref.current = 1;
		setState(1);
	}, []);
	const listed = useCallback(() => setState(ref.current), [ref, setState]);
	const optional = useMemo(() => call(b?.x?.y), [b?.x?.y]);
	const narrower = useMemo(() => call(b?.x), [b?.x?.y]);
	return <p onClick={stable} onBlur={listed}>{one}{wider}{optional}{narrower}{state}</p>;
}
export function Functions({ a }: any) {
	const local = () => a;
	const callback = useCallback(() => local(), []);
	const inner = useMemo(() => [1].map((x) => x + a.b), []);
	// eslint-disable-next-line react-hooks/memo-dependencies
	const off = useMemo(() => a, []);
	return <p onClick={callback}>{inner}{off}</p>;
}

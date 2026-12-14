import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Effects({ a, b }: any) {
	const ref = useRef(0);
	const [state, setState] = useState(0);
	useEffect(() => call(a), []);
	useEffect(() => call(a), [a, b]);
	useEffect(() => call(a, b), [b.x]);
	useEffect(() => call(a));
	useLayoutEffect(() => {
		setState(ref.current);
		call(state);
	}, [setState]);
	useEffect(() => call(a.b.c), [a.b.c]);
	return <p />;
}

import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

// What the compiler did not expect: these are in its own list of bugs.
import { bar, formatB, useFoo } from './lib';
export function useThunkDispatch(state: any, dispatch: any, extraArg: any) {
	const stateRef = useRef(state);
	stateRef.current = state;
	return useCallback(
		function thunk(action: any): any {
			if (typeof action === 'function') {
				return action(thunk, () => stateRef.current, extraArg);
			}
			dispatch(action);
			return undefined;
		},
		[dispatch, extraArg],
	);
}
export const YearsAndMonthsSince = () => {
	const diff = call();
	const months = Math.floor(diff.bar());
	return <>{months}</>;
};
export const Example = ({ data }: any) => {
	let a;
	let b: any;
	if (data) {
		({ a, b } = data);
	}
	const foo = useFoo(a);
	const value = useMemo(() => formatB(b), [b]);
	return <p>{foo}{value}</p>;
};
export const useFoot = () => {
	const [, setState] = useState<any>(null);
	try {
		const { data } = bar();
		setState({ data, error: null });
	} catch (err) {
		setState((_previous: any) => ({ loading: false, error: err }));
	}
};
export function Fine() {
	const item: any[] = [];
	const f = () => item.push(1);
	f();
	return <p>{item}</p>;
}
export const Disabled = () => {
	const diff = call();
	// eslint-disable-next-line react-hooks/invariant
	const months = Math.floor(diff.bar());
	return <>{months}</>;
};

import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Callbacks({ a, deps }: any) {
	const one = useMemo((x: any) => x, []);
	const two = useMemo(async () => a, [a]);
	const three = useMemo(function* () { yield a; }, [a]);
	const four = useMemo(() => a, deps);
	const five = useCallback(() => a, deps);
	const six = useMemo(() => a, [...deps]);
	const seven = useMemo(anything, []);
	const eight = React.useMemo(() => [a], [a + 1]);
	return <p>{one}{two}{three}{four}{five as any}{six}{seven}{eight}</p>;
}
export function Reassigns({ a }: any) {
	let local;
	const value = useMemo(() => {
		local = a;
		return a;
	}, [a]);
	const none = useMemo() as any;
	const fine = useMemo(() => {
		let inner = a;
		inner = 2;
		return inner;
	}, [a]);
	return <p>{value}{local}{none}{fine}</p>;
}
export function useDisabled(deps: any[]) {
	// eslint-disable-next-line react-hooks/use-memo
	return useMemo(() => 1, deps);
}
export function One({ deps }: any) {
	return useMemo(() => 1, deps);
}
export function Two({ deps }: any) {
	return useCallback(() => 1, deps);
}
export function Three({ a }: any) {
	const x = useMemo((x: any) => x, []);
	return <p>{x}{useMemo(async () => a, [a]) as any}</p>;
}
export function Four({ a }: any) {
	return <p>{useMemo(() => a, [a.b.c, a!.d, (a as any).e, a?.f?.g, a[0]])}</p>;
}

import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Values({ a }: any) {
	const nothing = useMemo(() => {
		call(a);
	}, [a]);
	useMemo(() => [a], [a]);
	React.useMemo(() => {
		call(a);
	}, [a]);
	const early = useMemo(() => {
		if (a) return;
		call();
	}, [a]);
	const some = useMemo(() => {
		if (a) return 1;
	}, [a]);
	const explicit = useMemo(() => undefined, []);
	const unused = useMemo(() => a, [a]);
	const throwing = useMemo(() => {
		throw new Error('x');
	}, []);
	return <p>{nothing}{early}{some}{explicit}{throwing}</p>;
}
export function useCallbacks(a: any) {
	useCallback(() => call(a), [a]);
	// eslint-disable-next-line react-hooks/void-use-memo
	useMemo(() => call(a), [a]);
	return a;
}

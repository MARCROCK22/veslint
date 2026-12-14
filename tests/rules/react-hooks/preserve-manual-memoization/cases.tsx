import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Dependencies({ a, b }: any) {
	const value = useMemo(() => call(a.x.y), [a.x]);
	const less = useMemo(() => call(a, b), [a]);
	const callback = useCallback(() => call(a?.x?.y), [a.x.y]);
	return <p onClick={callback}>{value}{less}</p>;
}
export function Optional({ data }: any) {
	return useMemo(() => {
		const x = [];
		x.push(data?.items);
		if (data.cond) x.push(data?.items);
		return x;
	}, [data?.items, data.cond]);
}
export function Mutated({ a }: any) {
	const list: any[] = [];
	const value = useMemo(() => call(list), [list]);
	list.push(a);
	call(list);
	return <p>{value}</p>;
}
export function Later({ a }: any) {
	const x = call(a);
	const value = useCallback(() => [x], [x]);
	anything.x = x;
	call(x, value);
	return <p onClick={value} />;
}
export function Ref({ propB }: any) {
	const ref = useRef<any>(null);
	return useCallback(() => {
		if (propB?.x.y) ref.current = propB.x.y;
	}, [propB?.x.y]);
}
export function Fine({ a, b }: any) {
	const value = useMemo(() => ({ a, b }), [a, b]);
	return <p>{value.a}</p>;
}
export function MixedOptional(props: any) {
	const data = useMemo(() => {
		return props.items.edges.nodes ?? [];
	}, [props.items?.edges?.nodes]);
	return <p>{data}</p>;
}
export function useConditional(a: any, b: any) {
	const x = useHelper(a);
	return useCallback(() => (x ? b.y.z : null), [x, b.y]);
}
export function useHelper(a: any) {
	const x: any[] = [];
	useHelper(null);
	x.push(a);
	return useCallback(() => [x], [x]);
}
export function useProperty(a: any, b: any) {
	return useMemo(() => [a.x(b)], [a.x, b]);
}
export function usePropertyCall(a: any, b: any) {
	return useCallback(() => a.x(b.y), [a.x, b.y]);
}
export function MissingRef({ a, b }: any) {
	const first = useRef(a);
	const second = useRef(b);
	const ref = a ? first : second;
	return useMemo(() => () => ref.current, []);
}
export function Disabled(props: any) {
	// eslint-disable-next-line react-hooks/preserve-manual-memoization
	const data = useMemo(() => props.items.edges ?? [], [props.items?.edges]);
	return <p>{data}</p>;
}

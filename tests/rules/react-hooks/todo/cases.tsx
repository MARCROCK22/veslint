import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Finally({ a }: any) {
	try {
		call(a);
	} finally {
		call();
	}
	return <p />;
}
export function Throws() {
	try {
		throw new Error('x');
	} catch {
		return <p />;
	}
}
export async function useAwaitFor(list: any) {
	for await (const x of list) call(x);
}
export function Classes() {
	class Inner {}
	return <p>{new Inner() as any}</p>;
}
export function Properties({ a }: any) {
	const o = {
		get x() { return a; },
		[a.b]: 1,
		method() { return a; },
	};
	return <p>{o.x}{new.target as any}</p>;
}
export function Operators({ a }: any) {
	let x = a;
	x ||= 1;
	a.b ??= 2;
	const { [a.c]: y, ...rest } = a;
	return <p {...rest}>{x}{y}{`${a}`}{anything`a${1}`}</p>;
}
export function Hoisted() {
	return inner();
	function inner() {
		return <p />;
	}
}
export function Labels({ list }: any) {
	outer: for (const a of list) {
		for (const b of a) {
			if (b) continue outer;
		}
	}
	let i;
	for (i in list) call(i);
	return <p>{import.meta.url}{import('./x') as any}</p>;
}
export function Fine() {
	return <p />;
}

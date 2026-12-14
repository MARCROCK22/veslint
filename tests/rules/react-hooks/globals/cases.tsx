import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

let count = 0;
let name: string | null = null;

export function Assigns({ a }: { a: string }) {
	count = 1;
	count++;
	name = a;
	[name] = [a];
	(window as any).title = a;
	document.title = a;
	return <div>{name}</div>;
}
export function useGlobal(value: string) {
	(globalThis as any).x = value;
	count -= 1;
	const assign = () => {
		name = value;
	};
	assign();
	return value;
}

// Events and effects can.
export function Later({ a }: { a: string }) {
	useEffect(() => {
		name = a;
	}, [a]);
	const onClick = () => {
		count += 1;
	};
	return <button onClick={onClick}>{a}</button>;
}
export function Children() {
	const render = () => {
		count = 2;
		return <b />;
	};
	return <Later a="a">{render()}</Later>;
}
export function Passed() {
	const render = () => {
		count = 2;
		return <b />;
	};
	return <Later a="a" {...{ render }}>{render as any}</Later>;
}
export const Tag = () => {
	const Foo = () => {
		name = 'a';
	};
	return <Foo />;
};
export function helper() {
	count = 3;
}
export function Off() {
	'use no memo';
	count = 4;
	return <i />;
}
export function Disabled() {
	// eslint-disable-next-line react-hooks/globals -- counted on purpose
	count = 5;
	return <i />;
}

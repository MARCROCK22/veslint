import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Calls({ a }: any) {
	const x = Helper();
	const y = anything.Make(a);
	const z = Allowed();
	const s = String(a);
	const n = Number(a) + Boolean(a as any);
	const q = new Helper();
	const { Local } = a;
	Local();
	return <p>{x}{y}{z}{s}{n}{q}{a.Upper()}</p>;
}
export function Single() {
	return Helper();
}
export function Method() {
	return <p>{anything.Make()}</p>;
}
declare const Helper: any;
declare const Allowed: any;
export function Constant() {
	return <p>{CONSTANT()}</p>;
}
declare const CONSTANT: any;
export function Disabled() {
	// eslint-disable-next-line react-hooks/capitalized-calls
	return <p>{Helper()}</p>;
}

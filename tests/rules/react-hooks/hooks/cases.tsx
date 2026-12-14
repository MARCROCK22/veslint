import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

declare const obj: any;
export function Conditional({ a }: any) {
	if (a) {
		useState(0);
	}
	const x = a ? useRef(1) : null;
	const y = a && useMemo(() => 1, []);
	return <p>{x as any}{y}</p>;
}
export function Early({ a }: any) {
	if (!a) return null;
	useEffect(() => {}, []);
	return <p />;
}
export function Loops({ list }: any) {
	for (const item of list) {
		useEffect(() => call(item));
	}
	while (call()) useCustom();
	return <p />;
}
function useCustom() {
	return useState;
}
export function Values({ useProp }: any) {
	const hook = useCustom;
	const h = useState;
	h();
	useProp();
	obj.useThing();
	const { useOther } = obj;
	useOther();
	return <p a={useCustom}>{hook()}</p>;
}
export function Nested() {
	const onClick = () => {
		useState(1);
	};
	useEffect(() => {
		useRef(1);
	});
	return <button onClick={onClick} />;
}
export function Locals({ a }: any) {
	const useLocal = a.b;
	useLocal();
	const z = use(a);
	if (z) use(anything);
	return <p />;
}
export function Fine() {
	const [x] = useState(0);
	React.useRef(1);
	return <p>{x}</p>;
}

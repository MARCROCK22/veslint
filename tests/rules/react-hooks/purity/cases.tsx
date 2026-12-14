import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Impure() {
	const now = Date.now();
	const date = new Date();
	const random = Math.random();
	const time = performance.now();
	return <div>{now}{random}{time}{date.getTime()}</div>;
}
export function useImpure() {
	const id = useMemo(() => Math.random(), []);
	const [state] = useState(Math.random());
	const [lazy] = useState(() => Math.random());
	const ref = useRef(Date.now());
	return { id, state, lazy, ref };
}
export function Later() {
	const onClick = () => call(Math.random());
	useEffect(() => {
		call(Date.now());
	}, []);
	return <button onClick={onClick} />;
}
export function Indirect() {
	const random = () => Math.random();
	const value = random();
	const { now } = Date;
	const m = Math;
	return <p>{value}{now()}{m.random()}</p>;
}
export function Shadowed({ Math }: any) {
	return <p>{Math.random()}</p>;
}
export const Disabled = () => {
	// eslint-disable-next-line react-hooks/purity
	const value = Math.random();
	return <p>{value}{globalThis.Math.random()}{window.performance.now()}</p>;
};

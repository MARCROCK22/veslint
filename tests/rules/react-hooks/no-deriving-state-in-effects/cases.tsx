import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Derived({ first, last }: any) {
	const [full, setFull] = useState('');
	const [other, setOther] = useState(0);
	const [count] = useState(1);
	useEffect(() => {
		setFull(first + ' ' + last);
	}, [first, last]);
	useEffect(() => {
		setFull(`${first}${count}`);
	}, [first, count]);
	useEffect(() => {
		setOther(1);
	}, [first]);
	useEffect(() => {
		setFull(first);
	}, []);
	useEffect(() => {
		setFull(first);
		call(first);
	}, [first]);
	useEffect(() => {
		if (first) setFull(last);
	}, [first, last]);
	return <p>{full}{other}</p>;
}
export function Plain({ value }: any) {
	const [state, setState] = useState(value);
	const doubled = value * 2;
	React.useEffect(() => {
		setState(doubled);
	}, [doubled]);
	useLayoutEffect(() => {
		setState(value);
	}, [value]);
	useEffect(() => {
		// eslint-disable-next-line react-hooks/no-deriving-state-in-effects
		setState(value);
	}, [value]);
	return <p>{state}</p>;
}

import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

let counter = { value: 0 };

// Props, state, context and what hooks return are not changed.
export function Props(props: { items: string[]; user: { name: string } }) {
	props.items.push('x');
	props.user.name = 'other';
	delete (props as any).user;
	return <div>{props.items}</div>;
}
export function State() {
	const [state, setState] = useState({ a: 0, list: [1] });
	const [reduced, dispatch] = useReducer((s: any) => s, {});
	state.a = 1;
	state.list.sort();
	reduced.b++;
	setState({ ...state, a: 2 });
	return <button onClick={() => dispatch({})}>{state.a}</button>;
}
export const useShared = (value: { current: number; nested: number[] }) => {
	const own = use(anything) as any;
	own.changed = true;
	value.nested[0] = 1;
	return value;
};

// After a value was given to JSX or to a hook.
export function Frozen({ a }: { a: number }) {
	const list: number[] = [];
	list.push(a);
	const element = <ul>{list}</ul>;
	list.push(2);
	const memo = useMemo(() => [a], [a]);
	memo.push(3);
	return <>{element}{memo}</>;
}

// Local values may be changed while they are made.
export function Local({ a }: { a: number }) {
	const x: any = {};
	x.a = a;
	const y = [x];
	y.push(call());
	for (const item of y) item.seen = true;
	return <div>{y.length}</div>;
}

// A variable that is assigned after the render, and a function used before its declaration.
export function Reassigned() {
	let local = 0;
	const onClick = () => {
		local = 1;
	};
	useEffect(() => {
		later();
	}, []);
	const later = () => call(local);
	return <button onClick={onClick}>{local}</button>;
}
export async function notAComponent(props: any) {
	props.x = 1;
}

// A module's variable in an effect or an event is not a problem of this rule.
export function Module() {
	const ref = useRef(0);
	useEffect(() => {
		counter.value = 1;
		ref.current = 2;
	}, []);
	// eslint-disable-next-line react-hooks/immutability
	counter.value = 2;
	return <i>{counter.value}</i>;
}

// Functions that change what they capture.
export function Captured({ onChange, data }: { onChange: (f: () => void) => void; data: any }) {
	const cache = new Map<string, number>();
	const change = () => {
		cache.set('a', 1);
	};
	onChange(change);
	const set = () => {
		data.x = 1;
	};
	return <Local a={1} {...{ change, set }} />;
}
export const Arrow = React.memo(({ 𠮷x }: any) => {
	𠮷x.é = '𠮷'; 𠮷x.z ??= 2; [𠮷x.q] = [1];
	return <p />;
});
export default React.forwardRef(function Inner(props: any, ref: any) {
	props.children[0] = null;
	return <p ref={ref} />;
});

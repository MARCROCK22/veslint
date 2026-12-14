import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

function make(): any {
	return () => <i />;
}
export function Nested() {
	const Inner = () => <b />;
	function Other() {
		return <b />;
	}
	return <div><Inner /><Other /></div>;
}
export function Called({ a }: any) {
	const Component = make();
	const Constructed = new (anything as any)();
	const Method = anything.make();
	let Chosen = Nested;
	if (a) {
		Chosen = make();
	}
	return <><Component /><Constructed a={1} /><Method></Method><Chosen /></>;
}
export function Static({ a, as: As }: any) {
	const Chosen = a ? Nested : Called;
	const Memo = useMemo(() => make(), []);
	const { Member } = anything;
	const Map = anything[a];
	return <As><Chosen a={a} /><Memo /><Member /><Map /></As>;
}
export function Disabled() {
	const Inner = () => <b />;
	// eslint-disable-next-line react-hooks/static-components
	return <Inner />;
}

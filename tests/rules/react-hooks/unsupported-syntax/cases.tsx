import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Evals({ a }: any) {
	eval('a');
	return <p>{a}</p>;
}
export function useEval() {
	return () => eval('1');
}
export function Shadowed({ eval: e }: any) {
	return <p>{e('1')}{(0, eval)('2')}</p>;
}
export function InnerClass() {
	class A {
		x = 1;
	}
	return <p>{new A().x}</p>;
}
export function With({ a }: any) {
	const f = function* () { yield a; };
	return <p>{f() as any}</p>;
}
export function Disabled() {
	// eslint-disable-next-line react-hooks/unsupported-syntax
	eval('1');
	return <p />;
}

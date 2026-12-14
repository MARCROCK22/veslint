import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Suppressed({ a }: any) {
	// eslint-disable-next-line react-hooks/exhaustive-deps
	useEffect(() => call(a), []);
	return <p />;
}
/* eslint-disable react-hooks/rules-of-hooks */
export function Block({ a }: any) {
	if (a) useState(1);
	return <p />;
}
/* eslint-enable react-hooks/rules-of-hooks */
export function After() {
	return <p />;
}
export function Other({ a }: any) {
	// eslint-disable-next-line no-console
	console.log(a); // eslint-disable-line react-hooks/exhaustive-deps
	return <p />;
}
/* eslint-disable react-hooks/exhaustive-deps, no-console */
export function Open() {
	return <p />;
}

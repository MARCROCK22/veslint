import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

// What the compiler reports here is an error for Babel's parser or for TypeScript too.
export function Deletes({ a }: any) {
	let x = 1;
	delete (a.b);
	const f = function () { 'use strict'; return x; };
	for (let i = 0, j = 1; i < j; i++) call(i);
	return <p>{f()}</p>;
}
export function Switches({ a }: any) {
	switch (a) {
		default:
		case 1:
			break;
	}
	return <svg:rect xlink:href="a" />;
}

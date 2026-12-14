import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Tries({ a }: any) {
	let element;
	try {
		element = <p>{a}</p>;
	} catch {
		element = null;
	}
	return element;
}
export function Returns() {
	try {
		return <><b /></>;
	} catch (error) {
		return <i>{String(error)}</i>;
	}
}
export function InCatch() {
	try {
		call();
	} catch {
		return <b />;
	}
	return null;
}
export function Nested() {
	try {
		try {
			call();
		} catch {
			return <b />;
		}
	} catch {
		return null;
	}
	return <i />;
}
export function Finally() {
	try {
		return <b />;
	} finally {
		call();
	}
}
export function Functions() {
	let render;
	try {
		render = () => <b />;
	} catch {
		render = () => null;
	}
	return render();
}
export function Disabled() {
	try {
		// eslint-disable-next-line react-hooks/error-boundaries
		return <b />;
	} catch {
		return null;
	}
}

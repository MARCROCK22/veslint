import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

// The rule reports the comments that disable the rules of React's hooks, and only when the compiler does
// not check those rules itself (tests/react-compiler-lint/own/suppressions.tsx).
export function Component({ a }: any) {
	useEffect(() => call(a), []);
	return <p />;
}

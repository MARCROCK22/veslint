import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Component({ a }: any) {
	'use memo if(yes)';
	return <p>{a}</p>;
}
export function Invalid({ a }: any) {
	'use memo if(1no)';
	return <p>{a}</p>;
}
export function Keyword({ a }: any) {
	'use memo if(true)';
	return <p>{a}</p>;
}
export function Two({ a }: any) {
	'use memo if(one)';
	'use memo if(two)';
	return <p>{a}</p>;
}
export function Empty() {
	'use memo if()';
	return <p />;
}
export function Wins() {
	'use memo';
	'use memo if(a-b)';
	return <p />;
}
export function Both() {
	'use no memo';
	'use memo if(a-b)';
	return <p />;
}

import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function Component({ a }: any) {
	'use memo if(yes)';
	'use memo if(1no)';
	return <p>{a}</p>;
}

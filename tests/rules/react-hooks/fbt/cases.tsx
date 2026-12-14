import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

import fbt from 'fbt';
export function Component({ a }: any) {
	return <fbt desc="a">{a}{fbt('x', 'y')}</fbt>;
}

import React, { use, useCallback, useEffect, useLayoutEffect, useMemo, useReducer, useRef, useState } from 'react';

declare const anything: any;
declare function call(...args: any[]): any;

export function make() {
	function Component() {
		useState(0);
		return <p />;
	}
	const useHook = () => useState(1);
	return { Component, useHook };
}

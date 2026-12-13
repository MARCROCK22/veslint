declare const useCallback: any, useEffect: any, useEffectEvent: any, useState: any;

export function Dangerous({ a, b }: any) {
	const [state, setState] = useState(0);
	const onEvent = useEffectEvent(() => a);
	const callback = () => a;
	const declared = function () { return b; };
	useEffect(() => { a; b?.c; }, []);
	useEffect(() => { onEvent(); }, [onEvent, b]);
	useEffect(() => { setState(a); });
	useEffect(callback, [b]);
	useCallback(() => { callback(); declared(); }, [callback, declared]);
	useEffect(() => { a; }, [a, 'b']);
	return [callback, state];
}

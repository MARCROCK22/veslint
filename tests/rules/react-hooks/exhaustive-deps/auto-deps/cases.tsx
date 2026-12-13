declare const useAutoEffect: any, useEffect: any, useMemo: any, useState: any;

export function Auto({ a }: any) {
	const [state, setState] = useState(0);
	useAutoEffect(() => { a; });
	useAutoEffect(() => { a; }, null);
	useAutoEffect(() => { a; }, undefined);
	useAutoEffect(() => { a; }, []);
	useAutoEffect(() => { setState(a); });
	useEffect(() => { setState(a); });
	useEffect(() => { a; }, null);
	useMemo(() => a);
	useMemo(() => a, null);
	return state;
}

declare const React: any, useCustomEffect: any, useOther: any, useEffect: any, useMemo: any;

export function Additional({ a }: any) {
	useCustomEffect(() => { a; }, []);
	useCustomEffect(() => { a; });
	useOther(() => { a; }, []);
	useOther(() => { a; });
	React.useCustomEffect(() => { a; }, []);
	useEffect(() => { a; });
	useEffect(() => { a; }, undefined);
	useEffect(() => { a; }, null);
	React.useEffect(() => { a; });
	useMemo(() => a);
	return null;
}

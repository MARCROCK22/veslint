declare const React: any, Children: any, A: any, list: any, a: any, p: any;

const arrays = [<A />, <A key="a" />, <A KEY="a" />, <A {...p} />, <></>, , a, <A {...{ key: 1 }} />];
const mapped = [
	list.map(() => <A />),
	list?.map((x: any) => <A key={x} />),
	list.map?.(() => <A a:key="x" />),
	list['map'](() => <A />),
	list[map](() => <A />),
	list.flatMap(() => <A />),
	list.map(() => a ? <A /> : <b />),
	list.map(() => a && <A />),
	list.map(() => (a && <A />) || a),
	list.map(() => <></>),
	list.map(),
	Array.from(list, () => <A />),
	Array.from(<A />),
	Array.from(list, (function () { return <A />; }) as any),
];
declare const map: any;
list.map(function () {
	if (a) {
		return <A />;
	} else if (p) return <b />;
	else {
		if (a) return <i key="i" />;
		return;
	}
	for (;;) {
		return <A />;
	}
	return <A {...p} key="a" />;
});
Children.toArray(list.map(() => <A />));
React.Children.toArray([<A />]);
a.Children.toArray([<A />]);
Children.toArray(Children.toArray([<A />]), [<b />]);
const repeated = <A><b key="a" /><b key="a" /><b {...p} key="c" /></A>;

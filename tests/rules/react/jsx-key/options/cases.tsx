/** @jsx Act.h */
declare const Act: any, React: any, A: any, list: any, p: any;

const fragments = [<></>, <A key="a" />];
list.map(() => <></>);
list.map(() => { return <>text</>; });
list.map(() => <A {...p} key="a" />);
list.map(() => <A key="a" {...p} />);
const spread = [<A {...p} key="a" />, <A {...p} key="b" />];
const children = <A><b key="a" /><b key="a" /><b key={1} /><b {...p} key={1} /><b key /><b key /></A>;
const same = [<b key="x" />, <b key='x' />, <b key="x" />];
Act.Children.toArray([<></>]);
React.Children.toArray([<></>]);

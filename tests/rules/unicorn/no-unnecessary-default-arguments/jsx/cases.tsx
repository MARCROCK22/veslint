declare global { namespace JSX { interface Element {} interface IntrinsicAttributes { key?: string } interface IntrinsicElements { div: any } interface ElementChildrenAttribute { children: {} } } }
declare const other: any;
type Props = { color?: string; size?: number; big?: boolean; mark?: string; children?: any; key?: string; required: string; 'data-x'?: string };
function Badge({ color = 'gray', size = 1, big = true, mark = '©', children = 'c', key = 'k', required = 'r', 'data-x': x = 'x' }: Props) { return null as any; }
export const a = <Badge color="gray" size={1} big mark="©" key="k" required="r" data-x="x" />;
export const b = <Badge color='gray' size={2} big={true} mark="&#169;" required="s" children="c" />;
export const c = <Badge mark="&copy;" required="s" color={'gray'}>c</Badge>;
export const d = <Badge required="s" {...other} color="gray" />;
export const e = <Badge required="s" color="gray" color="gray" />;
export const f = <Badge required="s" color="gray" v-if={1} />;
export const g = <Badge required="s" color="gray" vOn={1} />;
export const h = <Badge required="s" color="gray" vx={1} />;
export const i = <Badge required="s" color="gray" xml:a="b" />;
export const j = <Badge required="s" color={/* ñ */ 'gray'} size={/* 😀 */ 1} mark={/* a */'©'} />;
const Tabs = ({ text = 'a\tb', line = 'a\nb', entity = '&toString;', wide = '&#128512;', gray = `gray` }) => null as any;
export const k = <Tabs text="a	b" line="a
b" entity="&toString;" wide="&#128512;" gray={`gray`} />;
export const l = <div color="gray" />;
const lower = { Badge }; export const m = <lower.Badge required="s" color="gray" />;
const Typed: (props: { color: string }) => any = ({ color = 'gray' }) => null as any; export const n = <Typed color="gray" />;
let Changed = ({ color = 'gray' }) => null as any; export const o = <Changed color="gray" />;
const Static = ({ color = 'gray' }: { color?: string }) => null as any; Static.defaultProps = {}; export const p = <Static color="gray" />;
const $Badge = ({ color = 'gray' }: { color?: string } = {}) => null as any; export const q = <$Badge color="gray" />;
const Second = (first: any, { color = 'gray' }: { color?: string } = {}) => null as any; export const r = <Second color="gray" />;
Badge({ color: 'gray', required: 'r' });

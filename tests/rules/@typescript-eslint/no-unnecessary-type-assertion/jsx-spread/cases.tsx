// The parent of an assertion spread in JSX is a JSXSpreadAttribute, not a SpreadElement: the
// receiver counts, for `any` too.
declare const App: any;
declare const Box: (props: { a?: number; b?: string; children?: unknown }) => null;
declare const props: { a: number };
declare const loose: any;

export const a = <App {...(1 as any)} />;
export const b = <App {...( props as any )} />;
export const c = <App {...props as { a: number }} />;
export const d = <App {...((<T,>(x: T) => x)(props) as { a?: number })} />;
export const e = <Box {...(props as any)} />;
export const f = <Box {...(props as { a?: number })} />;
export const g = <Box {...(props as { a?: number; b?: string })} b="x" />;
export const h = <Box {...(loose as { a?: number })} />;
export const i = <Box {...(loose as any)} />;
export const j = <App><Box {...(props as any)}></Box></App>;
export const k = <App {...props!} />;
export const l = <Box {...(props as any as { a: number })} />;

// A SpreadElement: the receiver does not count.
export const m = [...([1] as any)];
export const n = { ...(props as any) };
export const o = <App a={{ ...(props as any) }} b={[...([1] as number[])]} />;

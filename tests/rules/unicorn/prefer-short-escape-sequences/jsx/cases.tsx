// JSX has no escapes.
declare namespace JSX { interface IntrinsicElements { p: any } }
export const a = <p title="\u000A" lang={'\u000A'} data-x={`\u000A`}>\u000A {"\u000A"}</p>;

// The value of an attribute has no escapes.
declare namespace JSX { interface IntrinsicElements { p: any } }
export const a = <p title="\x41" lang={'\x41'} data-x={`\x41`}>\x41 {"\x41"}</p>;

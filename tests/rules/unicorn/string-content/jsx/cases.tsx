// The value of an attribute has character references and no escapes.
declare namespace JSX { interface IntrinsicElements { p: any } }
export const a = <p title="no &amp; no" lang='it&#39;s no "no"' data-x={'no'} data-y={`no`}>no {'no'}</p>;
export const b = <p title="a \n -> b" />;

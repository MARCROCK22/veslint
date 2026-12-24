// JSX has no escapes.
declare namespace JSX { interface IntrinsicElements { p: any } }
export const a = <p title=" " lang={' '} data-x={` `}> {" "}</p>;

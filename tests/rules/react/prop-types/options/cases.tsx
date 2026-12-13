declare const React: any, PropTypes: any, custom: any;

export function A(props: any) { return <div>{props.a}{props.ignored}</div>; }
export function B(props: any) { return <div>{props.a}{props.ignored}{props.b.c}{props.d}</div>; }
B.propTypes = { a: PropTypes.string, b: custom({ c: PropTypes.string }) };

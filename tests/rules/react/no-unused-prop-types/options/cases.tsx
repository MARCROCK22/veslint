declare const React: any, PropTypes: any, custom: any;

export function A(props: any) { return <div>{props.a}</div>; }
A.propTypes = { a: PropTypes.shape({ b: PropTypes.string }), ignored: PropTypes.string, c: custom({ d: PropTypes.string }), e: PropTypes.string };

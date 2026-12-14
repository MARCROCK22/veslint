declare const React: any, PropTypes: any, createReactClass: any, rest: any;

// Reported, with a fix.
export class A extends React.Component {
	static propTypes = { c: PropTypes.any, a: PropTypes.any, B: PropTypes.any, 'a-b': PropTypes.any, 10: PropTypes.any, 9: PropTypes.any };
}
export const B: any = () => <div />;
B.propTypes = {
	// the second
	z: PropTypes.string, // after z
	/* the first */ a: PropTypes.string.isRequired,
	...rest,
	d: PropTypes.shape({ y: PropTypes.any, x: PropTypes.any }),
	'é': PropTypes.any /* é */,
	c: PropTypes.func,
};
export const C = createReactClass({ propTypes: { b: PropTypes.any, a: PropTypes.any } });
const shared = { b: PropTypes.any, a: PropTypes.any };
B.propTypes = shared;
// Not reported.
export class D extends React.Component { static propTypes = { B: PropTypes.any, a: PropTypes.any, ...rest, A: PropTypes.any }; static other = { b: 1, a: 1 }; }
type P = { b: string; a: string };
export const E = (props: P) => <div>{props.a}</div>;

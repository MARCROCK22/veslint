declare const React: any, PropTypes: any;

export function A({ a, b = 1, c = 2, d, ...rest }: { a?: string; b?: number; c: number; d: string }) { return <div {...rest}>{a}{b}{c}{d}</div>; }
export function B(props: { a?: string; b: string }) { return <div>{props.a}</div>; }
export function C({ a }: { a?: string }) { return <div>{a}</div>; }
C.defaultProps = { a: '' };
export class D extends React.Component {
	static propTypes = { a: PropTypes.string.isRequired, b: PropTypes.string };
	static defaultProps = { a: '' };
	render() { return <div />; }
}

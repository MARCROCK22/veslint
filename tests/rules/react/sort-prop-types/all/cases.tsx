declare const React: any, PropTypes: any;

export class A extends React.Component {
	static propTypes = {
		onChange: PropTypes.func,
		b: PropTypes.any,
		A: PropTypes.any.isRequired,
		onBlur: PropTypes.func.isRequired,
		s: PropTypes.shape({ onX: PropTypes.func, z: PropTypes.any, Y: PropTypes.any.isRequired }),
	};
}
type P = { onClick: () => void; b: string; A: string; 'c-d': number; m(): void };
export const B = (props: P) => <div>{props.b}</div>;
export function C(props: { b: string, a: string }) { return <div>{props.b}</div>; }

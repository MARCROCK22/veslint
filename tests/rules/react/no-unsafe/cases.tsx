declare const React: any, createReactClass: any;

export class A extends React.Component {
	componentWillMount() {}
	UNSAFE_componentWillUpdate() {}
	UNSAFE_componentWillMount = () => {};
	UNSAFE_componentWillReceiveProps() {}
	'UNSAFE_componentWillMount'() {}
}
export const B = createReactClass({ UNSAFE_componentWillMount() {}, componentWillUpdate() {} });
export const C = class extends React.PureComponent { static UNSAFE_componentWillMount() {} };
export class D { UNSAFE_componentWillMount() {} }

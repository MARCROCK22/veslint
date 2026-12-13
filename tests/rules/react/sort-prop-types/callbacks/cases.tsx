declare const React: any, PropTypes: any;

export class A extends React.Component { static propTypes = { c: PropTypes.any, onB: PropTypes.func, onA: PropTypes.func, b: PropTypes.any, only: PropTypes.any }; }

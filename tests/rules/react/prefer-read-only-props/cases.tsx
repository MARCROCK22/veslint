declare const React: any;

// Reported, with a fix.
type Props = { a: string; readonly b: number; c?: () => void };
export function A(props: Props) { return <div>{props.a}</div>; }
interface IProps { name: string; readonly other: string; 'quoted-name': number }
export const B = ({ name }: IProps) => <div>{name}</div>;
export const C = (props: { a: string; b: { c: number } }) => <div>{props.a}{props.b.c}</div>;
type ClassProps = { a: string };
export class D extends React.Component<ClassProps> { render() { return <div>{this.props.a}</div>; } }
// Not reported.
type Frozen = { readonly a: string };
export function E(props: Frozen) { return <div>{props.a}</div>; }
export const F = (props: Readonly<{ a: string }>) => <div>{props.a}</div>;
export function g(props: { a: string }) { return props.a; }

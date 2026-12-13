declare const React: any, other: any;

// Reported: what makes a new value each time.
export const A = ({ a = {}, b = [], c = () => 1, d = function () {}, e = class {}, f = new Map(), g = /x/g, h = Symbol('x'), i = <b /> }: any) => <div>{a}{b}{c}{d}{e}{f}{g}{h}{i}</div>;
export function B({ a = {} as any, 'b-c': d = [1], [other]: e = [2], f: { g = {} } = {}, ...rest }: any) {
	return <div>{a}{d}{e}{g}{rest}</div>;
}
export const C = React.memo(({ a = [] }: any) => <div>{a}</div>);
export const D = React.forwardRef(function D({ a = [] }: any, ref: any) { return <div ref={ref}>{a}</div>; });
// Not reported.
export const E = ({ a = 1, b = 'x', c = null, d = `t`, e = other, f = other(), g = Symbol }: any) => <div>{a}{b}{c}{d}{e}{f}{g}</div>;
export const F = (props: any) => <div>{props.a}</div>;
export const G = ({ a = {} }: any = {}) => <div>{a}</div>;
export function h({ a = [] }: any) { return a; }
export class I { render({ a = [] }: any) { return <div>{a}</div>; } }

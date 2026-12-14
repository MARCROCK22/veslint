declare const React: any;

export class A extends React.Component { state = {}; static other = 1; }
export class B extends React.Component { static state = {}; 'state' = {}; }
export class C extends React.PureComponent { state: any; constructor(props: any) { super(props); this.state = {}; } }
export class D { state = {}; }

// The components of JSDoc's `@extends`: reported.
/** @extends React.Component */
export class E extends D { state = {}; }
/**
 * Text.
 * @param {Array.<string>|function(new:a, ...b): void} x
 * @augments React.PureComponent
 */
export class F extends D { state = {}; }
/**
 * @this {a|b}
 * @extends React.Component
 */
const H = class extends D { state = {}; };
export { H };
// Not reported: the parser of the comment stops at a type it does not know.
/**
 * @param {(a: string) => void} x
 * @extends React.Component
 */
export class I extends D { state = {}; }
/** Text @extends React.Component */
export class J extends D { state = {}; }
/** @extends React.Component text */
export class K extends D { state = {}; }
/* @extends React.Component */
export class L extends D { state = {}; }
/** The name is not in the braces: @extends {React.Component} */
/** @extends {React.Component<{ a: string }>} */
export class G extends D { state = {}; }

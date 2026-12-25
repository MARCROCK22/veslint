/* eslint @stylistic/generator-star-spacing: [2, {named: {before: undefined}}], prefer-destructuring: [2, {VariableDeclarator: undefined}] */
/* eslint @stylistic/space-before-blocks: [2, {modules: undefined}], @stylistic/curly-newline: [2, {IfStatementConsequent: undefined, multiline: undefined}] */
/* eslint @stylistic/type-annotation-spacing: [2, {overrides: {variable: {after: undefined}}}], @stylistic/member-delimiter-style: [2, {overrides: {interface: {multiline: {requireLast: undefined}}}}] */
/* eslint @typescript-eslint/no-inferrable-types: [2, {ignoreParameters: undefined}], eqeqeq: [2, "always", {null: undefined}] */
// An option that is undefined in a comment is the default one, or hides it where the rule puts its options over the default ones.
export function *numbers (count: number = 2): Generator<number> {
  const list = [count];
  const first: number = list[0];
  yield first;
}

export namespace Inner{
  export const value:number = 1;
}

export class Outer{
  one : number = 2;
}

export interface Shape {
  side: number;
  color: string
}

export function same(a: number | null, b: number): boolean {
  if (a == null) { return false;
  }
  return a == b;
}

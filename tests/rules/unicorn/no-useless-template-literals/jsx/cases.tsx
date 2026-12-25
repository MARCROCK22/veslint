declare const foo: string, n: number;
declare function A(props: { a?: string; b?: `${number}px`; children?: unknown }): null;
export const a = <A a={`${foo}`} b={`${n}px`}>{`${foo}`} {`${'a'}`} {`a${'b'}`} {`${n}`}</A>;
export const b = <a title={`${foo}`} href={`a${1}`}>${'a'}</a>;

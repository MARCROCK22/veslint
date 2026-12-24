declare namespace JSX {
  interface IntrinsicElements { [name: string]: any }
  interface Element {}
}
declare const Tag: (props: any) => JSX.Element;
declare const Name: { Space: (props: any) => JSX.Element };
export const first = <Tag b a />;
export const second = <Name.Space a b c />;
export const third = <x-element a="1" b />;
export const fourth = <Name.Space d a />;
export const fifth = <p a bbb="2" cc="3">text</p>;

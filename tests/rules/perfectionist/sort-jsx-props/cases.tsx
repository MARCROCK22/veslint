declare namespace JSX {
  interface IntrinsicElements { [name: string]: any }
  interface Element {}
}
declare const props: object;
declare const Tag: (props: any) => JSX.Element;
declare const Name: { Space: (props: any) => JSX.Element };

export const sorted = <Tag a="1" b="2" c />;
export const simple = <Tag c="1" a={2} b />;
export const spread = <Tag d c {...props} b a {...props} />;
export const names = <Tag data-b="1" data-a="2" aria-label="x" xlink:href="#" xlink:actuate="y" B />;
export const children = (
  <Name.Space
    // z
    z="1"
    /* y */ y={() => {
      return 1;
    }} // after y
    // eslint-disable-next-line perfectionist/sort-jsx-props
    x
    w
  >
    <div id="1" className="2">
      text
    </div>
  </Name.Space>
);
export const generic = <Tag<string> b={<i title="1" lang="en" />} a />;
export const one = <Tag a />;
export const fragment = <><b hidden dir="ltr" /></>;

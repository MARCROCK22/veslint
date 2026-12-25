declare namespace JSX {
  interface IntrinsicElements { [name: string]: any }
  interface Element {}
}
declare const Tag: (props: any) => JSX.Element;
export const groups = (
  <Tag
    onClick={() => 1}
    onOther={props}
    title="x"

    ref={1}
    key={2}
    style={{
      a: 1,
    }}
    hidden
    disabled
  />
);
declare const props: object;

declare namespace JSX {
  interface IntrinsicElements { [name: string]: any }
  interface Element {}
}
declare const styled: any, css: any, other: any;
export const one = styled.div({ b: 1, a: { d: 1, c: 2 } });
export const two = styled(other)({ b: 1, a: 2 });
export const three = css({ b: 1, a: 2 });
export const four = styled.div(() => ({ b: 1, a: 2 }));
export const five = <div style={{ b: 1, a: 2 }} title={{ b: 1, a: 2 } as any} />;
export const six = other.div({ b: 1, a: 2 });
export const seven = styled.div(({ d, c }: any) => ({ b: 1, a: 2 }));
export const eight = css([{ b: 1, a: 2 }]);

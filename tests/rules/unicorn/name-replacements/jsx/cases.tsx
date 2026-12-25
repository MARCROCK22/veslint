declare namespace JSX { interface IntrinsicElements { [name: string]: any } }
const Btn = (props: { err: string; children?: any }) => <p title={props.err}>{props.children}</p>;
const err = 'a', ref = 1;
class Pkg { static Btn = Btn; }
export const first = <Btn err={err}><b ref={ref} /></Btn>;
export const second = <Pkg.Btn err="1">{[1].map((el, idx) => <i key={idx}>{el}</i>)}</Pkg.Btn>;
function render({ err, btn = <Btn err={err} /> }: any) { return btn; }
export const third = <err err={err}>{render(1)}</err>;

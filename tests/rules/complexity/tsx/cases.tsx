declare const a: any, b: any;
export const Shown = () => <div>{a && <b>{b ? 1 : 2}</b>}</div>;
export function Component({ name = 'x' }: { name?: string }) {
  return <>{name || 'none'}{[1].map(x => (x ? <i key={x} /> : null))}</>;
}
export class Old {
  state = a || b;
  render() {
    return <p onClick={() => a?.()}>{this.state ?? 1}</p>;
  }
}

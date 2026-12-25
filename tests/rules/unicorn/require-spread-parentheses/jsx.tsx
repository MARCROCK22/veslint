declare const props: { x: number };
declare const flag: boolean;
declare function load(): Promise<{ x: number }>;
declare function Component(all: { x?: number }): null;

export const logical = <Component {...flag && props} />;
export const conditional = <Component {...flag ? props : {}} />;
export const cast = <Component {...props as { x: number }} />;
export const comment = <Component {.../* ñ 😀 */ flag && props /* after */} />;
export const wrapped = <Component {...(flag && props)} />;
export const plain = <Component {...props} />;
export async function wait() {
  return <Component {...await load()} {...{ ...await load() }} />;
}

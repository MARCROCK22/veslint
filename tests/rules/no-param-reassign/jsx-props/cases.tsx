declare let other: any;
function Component(props: any, Name: any) {
  props.a = 1;
  (<Name title={props} /> as any).x = 1;
  (<Name.Part />).x = 1;
  (<div>{props}</div> as any).x = 1;
  other = <Name.Part />;
  return <div onClick={event => ((event as any).x = props)}>{(props.b = 1)}</div>;
}
export { Component };

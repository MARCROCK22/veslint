declare namespace JSX { interface IntrinsicElements { [name: string]: any } }
const Some_Component = (some_props: { some_name: string }) => <p title={some_props.some_name} data-some_name="a" />;
const Members = { Inner_Component: Some_Component };
export const first = <Some_Component some_name="a" />;
export const second = <Members.Inner_Component some_name={Members.Inner_Component.some_name} {...{ some_key: 1 }}>{(some_value: any) => some_value}</Members.Inner_Component>;
export const third = <some_element some:some_name="a" />;

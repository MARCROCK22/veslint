declare const MyApp: any;
declare const Other: any;
declare const props: any;
export const a = <MyApp onChange={props.change} />;
export const b = <Other change={props.handleChange} onChange={props.change} />;

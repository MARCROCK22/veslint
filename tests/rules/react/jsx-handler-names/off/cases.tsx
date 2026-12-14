declare const App: any;
declare const MyApp: any;
declare const Other: any;
declare const props: any;
export const a = <App change={props.handleChange} />;
export const b = <MyApp change={props.handleChange} />;
export const c = <Other change={props.handleChange} onChange={props.change} />;

declare const App: any;
declare const props: any;
declare const other: any;
export const a = <App {...props} {...other} />;
export const b = <App {...props} foo {...props} />;
export const c = <App {...props.a} {...props.a} {...props} {...props} {...props} />;

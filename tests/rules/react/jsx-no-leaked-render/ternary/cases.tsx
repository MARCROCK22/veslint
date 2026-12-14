declare const App: any;
declare const count: number;
declare const title: string;
export const a = <div>{!!count && <App />}</div>;
export const b = <div>{(count && title) && <App />}</div>;
export const c = <div>{!!!count && title}</div>;
export const d = <div>{count ? title : null}</div>;

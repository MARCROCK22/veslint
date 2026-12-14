declare const App: any;
declare const count: number;
declare const title: string;
export const a = <div>{count && <App />}</div>;
export const b = <div>{count ? <App /> : null}</div>;
export const c = <div>{count ? title : 'none'}</div>;
export const d = <div>{count && !title && title}</div>;
export const e = <div>{count && (title ? 'a' : 'b')}</div>;
export const f = <div>{!!count ? title : false}</div>;
export const g = <div>{count ? false : title}</div>;
export const h = (
  <div>
    {count && (
      <App>
        a
      </App>
    )}
  </div>
);

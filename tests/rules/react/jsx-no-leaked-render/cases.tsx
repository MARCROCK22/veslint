declare const App: any;
declare const count: number;
declare const items: string[];
declare const title: string;
const ready = true;
export const a = <div>{count && <App />}</div>;
export const b = <div>{items.length && <App>{title}</App>}</div>;
export const c = <div>{!!count && <App />}</div>;
export const d = <div>{count > 0 && <App />}</div>;
export const e = <div>{count ? <App /> : null}</div>;
export const f = <div>{ready && <App />}</div>;
export const g = <div>{count && title && 'text'}</div>;
export const h = <div>{(count || title) && <App />}</div>;
export const i = <div>{'' && <App />}</div>;
export const j = (
  <div>
    {count && (
      <App>
        a
      </App>
    )}
  </div>
);
export const k = <App foo={count && title} />;
export const l = <div>{!!count && title && title}</div>;

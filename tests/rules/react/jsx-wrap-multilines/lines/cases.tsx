declare const App: any;
declare const foo: any;
export const a = <App>
  text
</App>;
export const b = (<App>
  text
</App>);
export const c = (
  <App>
    text
  </App>);
export const d = foo &&
  <App>
    text
  </App>;
export const e = (
  <App
    foo={
      <App>
        text
      </App>
    }
    bar={<App>
      text
    </App>}
  >
    {foo &&
      <App>
        text
      </App>}
    {foo
      ? <App>
        text
      </App>
      : /* why */
        <App>
          text
        </App>}
  </App>
);
export const f = () =>
    <App>
      text
    </App>;

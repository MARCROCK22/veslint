declare const App: any;
export const a = (
  <App>
    text</App>
);
export const b = (
  <App>
    text
    </App>
);
export const c = <App>
  text
</App>;
export const d = [<App>
  text
    </App>];
export const e = (
  <>
    text
      </>
);
export const f = <App>text</App>;
export const g = <App<string>>
  text{1}
    </App>;
	export const h = <App>
		text
	</App>;
export const i = <App>{
  1
}</App>;
export const j = <App
  foo
>𝒜
  text /* text */ </App>;
export const k = [1, <>
  text
</>, <a:b>

      </a:b>];
export const l = <App>
  <App.Item>
  </App.Item></App>;

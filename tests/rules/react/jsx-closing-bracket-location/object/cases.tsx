declare const App: any;
export const a = [1].map(() => <App
  foo
                              />);
export const b = [1].map(() => <App
  foo
>a</App>);
export const c = (
	<App
		foo
		bar>
		a
	</App>
);

declare const App: any;
declare const props: any;
declare function doSomething(): void;
declare function onSomething(): void;
export const a = <App whenA={doSomething} b={onSomething} whenC={() => doSomething()} />;
export const b = <App whenA={() => props.onA()} b={() => props.onA()} whenC={onSomething} />;

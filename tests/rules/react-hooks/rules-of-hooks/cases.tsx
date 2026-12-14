// react-hooks/rules-of-hooks: the fixtures. Upstream's own cases are in upstream.json.
declare const React: any;
declare function useState<T>(value?: T): [T, (value: T) => void];
declare function useEffect(callback: () => void, deps?: unknown[]): void;
declare function useLayoutEffect(callback: () => void, deps?: unknown[]): void;
declare function useEffectEvent<T>(callback: T): T;
declare function useFoo(...args: unknown[]): any;
declare function use<T>(resource: T): any;
declare function memo<T>(component: T): T;
declare function Child(props: Record<string, unknown>): any;
declare const cond: boolean;
declare const list: string[];
declare const api: any;

// Called in order: nothing to report.
export function Good({ open }: { open: boolean }) {
  const [a] = useState(1);
  React.useMemo(() => a, [a]);
  const b = use(api);
  if (open) {
    use(b);
  }
  return <Child a={a} b={useFoo()} />;
}

// Conditionally, and after an early return.
export function Conditional({ open }: { open: boolean }) {
  if (open) {
    useState(1);
  }
  open && useFoo();
  const c = open ? useFoo() : null;
  return c;
}
export function EarlyReturn({ open }: { open: boolean }) {
  if (open) return null;
  useState(1);
  return <Child />;
}
export function useSwitch(kind: string) {
  switch (kind) {
    case 'a':
      return useFoo();
    default:
      React.useMemo(() => 1, []);
  }
  Custom.useThing();
  custom.useThing();
  React['useMemo'](() => 1, []);
}
declare const Custom: any;
declare const custom: any;

// In a loop.
export function Loops() {
  for (const item of list) {
    useFoo(item);
    use(item);
  }
  while (cond) {
    useFoo();
    if (cond) break;
  }
  do {
    useFoo();
    use(api);
  } while (cond);
  list.map(item => useFoo(item));
}

// In a try block.
export function Try() {
  try {
    use(api);
    React.use(api);
    useFoo();
  } catch {
    use(api);
  } finally {
    useFoo();
  }
}

// Where there is no component nor Hook.
useFoo();
export function helper() {
  useFoo();
}
export const object = {
  useInside: () => useFoo(),
  render() {
    useFoo();
  },
  [String(cond)]: () => useFoo(),
};
export class Component {
  field = useFoo();
  handler = () => {
    useFoo();
  };
  render() {
    useFoo();
  }
  static {
    useFoo();
  }
}
export async function AsyncComponent() {
  useFoo();
  return null;
}
[() => useFoo(), memo(() => useFoo()), React.forwardRef(function () { useFoo(); })];
export function useCallbacks() {
  list.forEach(() => {
    useFoo();
    use(api);
  });
  const { useDefault = () => useFoo() } = api;
  return useDefault;
}
let useAssigned: unknown;
useAssigned = () => useFoo();
export { useAssigned };

// The code path analysis of the plugin is not ESLint's: a generator is not left at a `yield`, and a
// call in a `catch` with a `finally` does not fork the path.
export function* Generator() {
  yield 1;
  useFoo();
  yield useFoo();
}
export function CatchWithFinally() {
  try {
    api();
  } catch {
    api();
    useFoo();
  } finally {
    api();
  }
  useFoo();
}
export function NullishOfAnd({ a }: { a: any }) {
  (a && cond) ?? api();
  useFoo();
}

// Code no path reaches: the Hook counts in the code path around the function, if there is one.
export function Unreachable() {
  return null;
  useFoo();
}

// The functions of useEffectEvent.
export function Events({ value }: { value: number }) {
  const onEvent = useEffectEvent(() => value);
  const other = useEffectEvent(() => onEvent());
  useEffect(() => {
    onEvent();
    other();
  }, []);
  React.useLayoutEffect(() => onEvent());
  onEvent();
  const copy = { onEvent, other };
  type OfEvent = typeof onEvent;
  const typed: OfEvent = onEvent;
  useFoo(onEvent);
  useEffectEvent(() => 1);
  return (
    <Child a={copy} b={typed} onClick={useEffectEvent(() => 2)} onChange={onEvent}>
      {React.useEffectEvent(() => 3)}
    </Child>
  );
}
export const NotRecorded = function ({ value }: { value: number }) {
  const onEvent = useEffectEvent(() => value);
  return onEvent();
};

// Suppressed by Flow's comment on the line before.
export function Suppressed() {
  if (cond) {
    // $FlowFixMe[react-rule-hook] a reason
    useFoo();
    /* $FlowFixMe[react-rule-hook]
     */
    useFoo();
    // $FlowFixMe[react-rule-hook]

    useFoo();
  }
}

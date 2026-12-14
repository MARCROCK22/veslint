// The option `additionalHooks` is in the schema, and the rule does not read it.
declare function useCustomEffect(callback: () => void): void;
declare function useEffectEvent<T>(callback: T): T;

export function Component() {
  const onEvent = useEffectEvent(() => 1);
  useCustomEffect(() => {
    onEvent();
  });
  return null;
}

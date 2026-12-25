<script module lang="ts">
  // What eslint-plugin-unicorn does otherwise in a file it does not take for TypeScript source: not a .ts
  // by its name, and of ScriptKind Deferred for the project service.
  export const spaces = ['    ', `\t\t\t`];

  class Base {
    protected hidden(value: number) {
      return value;
    }
    same(value: number) {
      return value;
    }
  }

  export class Child extends Base {
    hidden(value: number) {
      return super.hidden(value);
    }
    same(value: number) {
      return super.same(value);
    }
  }

  declare const iterable: Iterable<object> | undefined;
  declare const list: object[] | undefined;
  export const weak = [new WeakSet(iterable ?? []), new WeakSet(list ?? [])];

  declare const box: { value: any; text: string; size: number };
  export const least = [
    box.value > 50 ? 50 : box.value,
    box.text > 'a' ? 'a' : box.text,
    box.size > 50 ? 50 : box.size,
  ];

  export class PlainError extends Error {
    name = 'PlainError';
    constructor(message) {
      super(message);
    }
  }
  export class TypedError extends Error {
    name = 'TypedError';
    constructor(message: string) {
      super(message);
    }
  }

  export function gathered(values?: Iterable<object>) {
    return new WeakSet(values ?? []);
  }
  export function sized(this: { size: number }, count?: number) {
    return count ?? this.size;
  }
  export class View {
    size = 1;
    read(this: View, count?: number) {
      return count ?? this.size;
    }
    plain(count?: number) {
      return count ?? this.size;
    }
  }

  export function mapped(source: Record<string, number>, key: string) {
    const entries = Object.fromEntries(Object.entries(source));
    const kept = Object.fromEntries([['a', /* kept */ 1]]);
    return [entries.a, entries[key], Object.keys(entries), kept.a];
  }
</script>

<p>{'    '}</p>

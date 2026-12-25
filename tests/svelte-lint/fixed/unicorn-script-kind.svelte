<script module lang="ts">

  /*
   * What eslint-plugin-unicorn does otherwise in a file it does not take for TypeScript source: not a .ts by its name, and of ScriptKind Deferred for the project service.
   */
  export const spaces = [" ".repeat(4), "\t".repeat(3)];

  class Base {

      same (value: number) {

          return value;

      }

      protected hidden (value: number) {

          return value;

      }

  }

  export class Child extends Base {

      hidden (value: number) {

          return super.hidden(value);

      }

      same (value: number) {

          return super.same(value);

      }

  }

  declare const iterable: Iterable<object> | undefined;
  declare const list: object[] | undefined;
  export const weak = [new WeakSet(iterable), new WeakSet(list)];

  declare const box: {"size": number;text: string; "value": any;};
  export const least = [
      box.size > 50
          ? 50
          : box.size,
      box.text > "a"
          ? "a"
          : box.text,
      box.value > 50
          ? 50
          : box.value
  ];

  export class PlainError extends Error {

      name = "PlainError";

      constructor (message, options) {

          super(message, options);

      }

  }
  export class TypedError extends Error {

      name = "TypedError";

      constructor (message: string, options?: ErrorOptions) {

          super(message, options);

      }

  }

  export class View {

      size = 1;

      plain (count: number = this.size) {

          return count;

      }

      read (this: View, count?: number) {

          return count ?? this.size;

      }

  }
  export function gathered (values?: Iterable<object>) {

      return new WeakSet(values);

  }
  export function mapped (source: Record<string, number>, key: string) {

      const entries = Object.fromEntries(Object.entries(source));
      const kept = new Map([[1, /* kept */ "a"]]);
      return [entries.a, entries[key], kept.get("a"), Object.keys(entries)];

  }

  export function sized (this: {size: number}, count?: number) {

      return count ?? this.size;

  }
</script>

<p>{" ".repeat(4)}</p>

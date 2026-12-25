<script module lang="ts">
  /** @type {number} */
  export const first = 1;

  export const spaces = ['    ', `\t\t\t`];
  declare const iterable: Iterable<object> | undefined;
  export const weak = new WeakSet(iterable ?? []);

  export function resize(size?: number) {
    /** @type {typeof size} */
    const previous = undefined;
    return [previous, size ?? 0];
  }
  export function scale(size?: number) {
    /** @type {typeof sizes} */
    const previous = undefined;
    return [previous, size ?? 0];
  }
</script>

<p>{'    '}</p>

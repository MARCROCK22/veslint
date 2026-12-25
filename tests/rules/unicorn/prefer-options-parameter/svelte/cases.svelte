<script module lang="ts">
  interface Options { a?: string }
  export function outer(text = 'ñ', options?: Options) { return [text, options]; }
</script>

<script lang="ts">
  const inner = (text = '😀', options: Options = {}) => [text, options];
</script>

<p title={String(((a = 1, options: Options = {}) => [a, options])())}>😀 {inner()} {((a = 1, { b } = { b: 1 }) => a + b)()}</p>
{#snippet row(text = 'a', options: Options = {})}{text}{options.a}{/snippet}
{@render row()}

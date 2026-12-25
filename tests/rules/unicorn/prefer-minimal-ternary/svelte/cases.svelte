<script module lang="ts">
  export function call(value: string | number) {
    return String(value);
  }
</script>
<script lang="ts">
  let { test, box }: { test: boolean; box: { x: number; y: number } } = $props();
  const calls = $derived(test ? call('ñ') : call('😀'));
</script>
<p title={test ? call(1) : call(2)}>{test ? call(1) : call(2)} {calls}</p>
{#if test ? 'x' in box : 'y' in box}{test ? { a: 1, b: 1 } : { a: 1, b: 2 }}{/if}
<button onclick={() => (test ? call(1) : call(2))}>{test ? call(/* keep */ 1) : call(2)}</button>

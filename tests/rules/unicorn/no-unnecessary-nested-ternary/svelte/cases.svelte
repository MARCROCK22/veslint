<script module lang="ts">
  export const pick = (a: boolean, b: boolean) => (a ? 1 : b ? 1 : 2);
</script>
<script lang="ts">
  let { a, b, kind }: { a: boolean; b: boolean; kind: 'a' | 'b' | 'c' } = $props();
  const both = $derived(a ? (b ? 'ñ' : '😀') : '😀');
</script>
<p title={a ? (b ? 'x' : 'y') : 'y'}>{a ? 1 : b ? 2 : 1} {both}</p>
{#if kind === 'a' ? 1 : kind === 'b' ? 2 : 1}<i></i>{/if}
{#each a ? (b ? [1] : []) : [] as item}{kind === 'a' ? item : kind === 'b' ? 2 : item}{/each}

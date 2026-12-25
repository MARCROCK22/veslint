<script module lang="ts">
  export const isKnown = (kind: string) => kind === 'a' || kind === 'b' || kind === 'c';
</script>

<script lang="ts">
  const { kind }: { kind: string } = $props();
  const known = $derived(kind !== 'a' && kind !== 'b' && kind !== 'c');
</script>

{#if kind === 'a' || kind === 'b' || kind === 'c'}ñ 😀 {known}{/if}
<button onclick={() => kind !== 'a' && kind !== 'b' && kind !== 'c'}>b</button>

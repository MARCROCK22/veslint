<script module lang="ts">
  export function outer(a = 1, b: string) { return a + b; }
</script>
<script lang="ts">
  const inner = (a = 1, b: string) => a + b;
</script>
<button onclick={(a = 1, b: string) => inner(a, b)}>{outer(1, '')}</button>
{#snippet row(a = 1, b: number)}{a}{b}{/snippet}

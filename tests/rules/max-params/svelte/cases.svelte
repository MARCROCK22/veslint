<script module lang="ts">
  export function outer(a: string, b: string, c: string, d: string) { return a + b + c + d; }
</script>
<script lang="ts">
  const inner = (a: string, b: string, c: string, d: string) => a + b + c + d;
</script>
<button onclick={(a, b, c, d) => inner(a, b, c, d)}>{outer('', '', '', '')}</button>
{#snippet row(a: number, b: number, c: number, d: number)}{a}{b}{c}{d}{((x, y, z, w) => x)(1, 2, 3, 4)}{/snippet}

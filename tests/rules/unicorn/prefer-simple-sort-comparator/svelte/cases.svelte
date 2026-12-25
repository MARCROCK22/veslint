<script module lang="ts">
  const numbers = [3, 1, 2];
  const strings = ['é', '😀'];
  numbers.sort((a, b) => a > b ? 1 : -1);
</script>

<script lang="ts">
  const sorted = numbers.toSorted((ñ, é) => { if (ñ > é) { return 1; } return -1; });
  strings.sort((a, b) => a > b ? 1 : -1);
</script>

<p title={numbers.toSorted((a, b) => a > b ? 1 : -1)}>ñ {numbers.toSorted((a, b) => a > b ? 1 : -1)}</p>
<button onclick={() => { numbers.sort((a, b) => a < b ? 1 : -1); }}>😀</button>
{#if numbers.toSorted((a, b) => a > b ? 1 : -1)}<i>{numbers.toSorted((a, b) => a > b ? 1 : -1)}</i>{/if}
{#each numbers.toSorted((a, b) => a > b ? 1 : -1) as item}{item}{/each}
{#if numbers}{@const inner = strings.toSorted((a, b) => a > b ? 1 : -1)}{inner}{/if}

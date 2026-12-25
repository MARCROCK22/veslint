<script module lang="ts">
  const numbers = [3, 1, 2];
  numbers.sort((a, b) => a > b);
  const before = (a: number, b: number): boolean => a < b;
</script>

<script lang="ts">
  const sorted = numbers.toSorted((ñ, é) => ñ < é);
  numbers.sort(before);
  new Set([1]).sort((a, b) => a > b);
</script>

<p title={numbers.toSorted((a, b) => a > b)}>ñ {numbers.toSorted((a, b) => a > b)}</p>
<button onclick={() => { numbers.sort((a, b) => a < b); numbers.sort(before); }}>😀</button>
{#if numbers.toSorted((a, b) => a > b)}<i>{numbers.toSorted((a, b) => a > b)}</i>{/if}
{#each numbers.toSorted((a, b) => a > b) as item}{item}{/each}
{#if numbers}{@const inner = numbers.toSorted(before)}{inner}{/if}

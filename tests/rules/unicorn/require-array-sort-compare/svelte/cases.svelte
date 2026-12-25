<script module lang="ts">
  const numbers = [3, 1, 2];
  numbers.sort();
</script>

<script lang="ts">
  const sorted = numbers.toSorted(undefined);
  numbers.sort(/* é😀 */);
  new Int8Array(2).sort();
</script>

<p title={numbers.toSorted()}>ñ {numbers.toSorted()}</p>
<button onclick={() => { numbers.sort(); numbers.sort(undefined); }}>😀</button>
{#if numbers.toSorted()}<i>{numbers.toSorted()}</i>{/if}
{#each numbers.toSorted() as item}{item}{/each}
{#if numbers}{@const inner = numbers.toSorted()}{inner}{/if}

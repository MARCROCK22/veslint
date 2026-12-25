<script module lang="ts">
  const values = [3, 1, 2];
  const minimum = values.sort((a, b) => a - b)[0];
</script>

<script lang="ts">
  const numbers: number[] = [3, 1, 2];
  const maximum = numbers.toSorted((a, b) => a - b).at(-1);
  const text = 'é😀' + numbers.toSorted((a, b) => b - a)[0];
  const words = ['a', 'b'];
  const word = words.sort((a: any, b: any) => a - b)[0];
</script>

<p title={numbers.toSorted((a, b) => a - b)[0]}>ñ {numbers.toSorted((a, b) => a - b)[0]}</p>
<button onclick={() => { values.push(numbers.sort((a, b) => a - b)[0]); }}>😀</button>
{#if numbers.toSorted((a, b) => a - b)[0]}<i>{numbers.toSorted((a, b) => a - b)[0]}</i>{/if}
{#each [values.sort((a, b) => b - a)[0]] as item}{item}{/each}

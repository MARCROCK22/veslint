<script module lang="ts">
  let first: number[] = [];
  for (const chunk of [[1], [2]]) {
    first = first.concat(chunk);
  }
</script>

<script lang="ts">
  let second: number[] = [];
  for (const chunk of [[1], [2]]) second = (second.concat(chunk, first));
  const one = 1;
</script>

<p title={second.concat(first)}>ñ {second.concat(first)}</p>
<button onclick={() => { let third: number[] = []; for (const item of first) { third = third.concat(item); } }}>😀</button>
{#if second.concat(first)}<i>{second.concat(first)}</i>{/if}
{#each first as item}{(second = second.concat(item))}{/each}

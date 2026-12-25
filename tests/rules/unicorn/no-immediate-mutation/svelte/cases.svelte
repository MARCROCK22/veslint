<script module lang="ts">
  const kept: number[] = [1];
  kept.push(2);
  const shared: number[] = [1];
</script>
<script lang="ts">
  shared.push(2);
  const own: number[] = [1];
  own.push(2);
  let later: number[];
  later = [3];
  later.push(4);
  'use strict';
</script>
<button onclick={() => { const inner = [1]; inner.push(2); return inner; }}>a</button>
{later.push(4)}
{#each own as item}
  {@const pair = [item]}
  {pair.push(1)}
{/each}

<script module lang="ts">
  const shared = new Set([1, 2]);
  export const inModule = Array.from(shared).map(value => value * 2);
  const last: number[] = [];
</script>

<script lang="ts">
  for (const value of shared) last.push(value * 2);
  const doubled: number[] = [];
  for (const value of shared) doubled.push(value * 2);
  const read: number[] = [];
  for (const value of shared) read.push(value * 2);
</script>

<p title={String(Array.from(shared).map(value => value * 2))}>ñ 😀 {doubled}{() => read}</p>
{#each Array.from(shared).map((value, index) => value * index) as item}{item}{/each}
<button onclick={() => { const all = []; for (const value of shared) all.push(value + 1); console.log(all); }}>b</button>

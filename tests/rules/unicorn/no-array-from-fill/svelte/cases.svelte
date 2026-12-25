<script module lang="ts">
  const zeros = Array.from({length: 3}).fill(0);
</script>

<script lang="ts">
  const ones = Array.from({'length': 3}).fill('é😀');
</script>

<p title={Array.from({length: 2}).fill(1)}>ñ {Array.from({length: 2}).fill(1)}</p>
<button onclick={() => { zeros.push(Array.from({length: 2}).fill(1)); }}>😀</button>
{#if Array.from({length: 2}).fill(1)}<i>{Array.from({length: 2}).fill(1)}</i>{/if}
{#each Array.from({length: 3}).fill(0) as item}{item}{/each}

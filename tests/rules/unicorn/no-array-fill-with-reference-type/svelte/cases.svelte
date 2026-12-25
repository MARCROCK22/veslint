<script module lang="ts">
  const shared = {a: 1};
  const filled = new Array<unknown>(3).fill(shared);
  filled.fill(0);
</script>

<script lang="ts">
  const pattern = /é😀/g;
  const again = new Array<unknown>(3).fill(pattern);
  again.fill([]);
</script>

<p title={again.fill({})}>ñ {again.fill({})}</p>
<button onclick={() => { filled.fill([]); }}>😀</button>
{#if again.fill({})}<i>{again.fill({})}</i>{/if}
{#each new Array(3).fill(new Map()) as item}{item}{/each}
{#if shared}{@const inner = new Array(3).fill([])}{inner}{/if}

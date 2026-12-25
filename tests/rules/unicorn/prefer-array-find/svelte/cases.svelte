<script module lang="ts">
  const shared = [1, 2, 3];
  export const inModule = shared.filter(value => value > 1)[0];
</script>

<script lang="ts">
  const items = shared.filter(value => value > 1);
  const used = shared.filter(value => value > 2);
  const [second] = shared.filter(value => value === 2);
</script>

<p title={String(shared.filter(value => value > 1).shift())}>ñ 😀 {items[0]}{second}{shared.filter(value => value > 1).at(-1)}</p>
{#if used[0]}{@const [first] = shared.filter(value => value > 1)}<i>{first}{used.length}</i>{/if}
{#each shared.filter(value => value > 1).slice(-1) as item}{item}{/each}
<button onclick={() => { const [clicked] = shared.filter(value => value > 1); console.log(clicked); }}>b</button>

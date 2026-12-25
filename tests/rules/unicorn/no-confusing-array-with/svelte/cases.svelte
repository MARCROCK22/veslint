<script module lang="ts">
  const values = [1, 2, 3];
  const last = values.with(-1, 4);
</script>

<script lang="ts">
  const names = ['é', '😀'];
  const other = names.with(names.length, 'ñ');
</script>

<p title={names.with(-1, 'a')}>ñ {names.with(-1, 'a')}</p>
<button onclick={() => { names.with(-1, 'a'); }}>😀</button>
{#if names.with(-1, 'a')}<i>{names.with(-1, 'a')}</i>{/if}
{#each names.with(names.length, 'a') as item}{item}{/each}

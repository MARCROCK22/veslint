<script lang="ts">
  let list: any[] = $state([]);
  function f(a: any) {
    a = 1;
    a.x = 1;
    return a;
  }
</script>
<button onclick={(event: any) => { event = 1; event.x = 1; }}>{f(1)}</button>
{#each list as item, index}
  <input bind:value={item.x} oninput={() => { item = 1; item.x = 1; index = 2; }} />
{/each}
{#snippet row(cell: any)}
  <p onclick={() => { cell = 1; cell.x = 1; }}>{cell}</p>
{/snippet}
{#await f(1) then value}<p onclick={() => (value = 1)}>{value}</p>{/await}
{@render row(1)}
{((x: any) => (x = 1))(1)}{((x: any) => (x.y = 1))({})}

<script module lang="ts">
  const table: Record<string, number> = {};
  // @ts-ignore
  export const known = table[{}];
</script>

<script lang="ts">
  let { list, name }: { list: string[]; name: string } = $props();
  // @ts-ignore
  const wrong = $derived(table[list]);
  const right = $derived(table[name]);
  // @ts-ignore
  const more = $derived({ [list]: 'ñ 😀', [name]: 1, [table]: 1 });
</script>

<p title={table[list]}>{table[{}]}{wrong}{right}{more}</p>
{#each list as item, index (table[item])}
  {@const own = {}}
  {table[item]}{table[index]}{table[own]}{table[list]}
{/each}

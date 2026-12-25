<script module lang="ts">
  export const outer: any = {}; const foo = outer.foo;
</script>
<script lang="ts">
  let { value }: { value: any } = $props();
  const bar = value.bar;
  let first = $state(value[0]);
  let baz = $derived(value.baz);
  $effect(() => { first = value[0]; const z = value.z; });
</script>
{#each value.list as item}
  {@const id = item.id}
  {@const head = item[0]}
  {@const other = item.name}
  <button onclick={() => { const target = item.target; first = item[0]; }}>{id}{head}{other}{bar}{baz}{foo}</button>
{/each}
{#snippet row(a: any)}{(() => { const b = a.b; return b; })()}{/snippet}

<script module lang="ts">
  declare const other: string;
  export const known = !other.match(/a/);
</script>

<script lang="ts">
  let { value, pattern, any }: { value: string; pattern: RegExp; any: any } = $props();
  const found = $derived(!value.match(/ñ 😀/));
  function read(...all: unknown[]) {
    return String(all);
  }
</script>

{value.search(/x/) !== -1}{found}
<div>{value.match(/x/) ? 'yes' : 'no'}</div>
{#if value}{value.search(/x/) !== -1}{/if}
{ value.search(/x/) !== -1}
{/* keep */ value.search(/x/) !== -1}
{@html value.search(/x/) !== -1}
<div style:color={value.search(/x/) !== -1 ? 'red' : 'blue'} class:a={value.match(/x/)}></div>
{(value.search(/x/) !== -1)}
{value.search(/x/) === -1}
<div title={String(value.search(/x/) !== -1)} hidden={!!value.match(pattern)}></div>
{#if value.search(/x/) !== -1}yes{:else if value.match(/x/)}no{/if}
{#if /x/.exec(value)}a{/if}
{#if any.match(/x/).length > 0}a{/if}
{#if any.match(/x/).length}a{/if}
<button onclick={() => value.search(/x/) !== -1}>test</button>
<button onclick={() => { if (value.match(/x/)) read(); }}>test</button>
{value.search(/* keep */ /x/) !== -1}
{#each value.match(/x/) ? ['a'] : [] as item (item)}{!item.match(/x/)}{/each}

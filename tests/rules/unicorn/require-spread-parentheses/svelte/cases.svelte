<script module lang="ts">
  declare const many: string[] | undefined;
  export const all = [...many ?? []];
</script>

<script lang="ts">
  let { list, other, flag }: { list?: string[]; other: string[]; flag: boolean } = $props();
  const items = [...(other ?? []), ...other || []];
  function read(...all: unknown[]) {
    return String(all);
  }
</script>

<p {...flag ? { id: 'ñ 😀' } : {}} title={read(...list ?? other)}>{[...list || other]}{items}</p>
<p {...(flag ? { id: 'a' } : {})} title={read(...(list ?? other))}></p>
<p {...{ ...flag && { id: 'a' } }}></p>
{#each [...list ?? other] as item (item)}
  {@const letters = [...item + 'a']}
  <button onclick={() => read(.../* one */ list ?? other)}>{letters}</button>
{/each}

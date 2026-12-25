<script module lang="ts">
  export const inModule = [0XaB, 1E3, 0xffn, 0B11, 0xAB, `${0Xab}`, -1.5E-3];
</script>
<script lang="ts">
  const name = 'x';
  let { shown }: { shown: boolean } = $props();
  const all = $derived([0XaB, 1E3, 0xffn, 0B11, 0xAB, `${0Xab}`, -1.5E-3]);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = 0XaB) {
    use(0XaB, 1E3, 0xffn, 0B11, 0xAB, `${0Xab}`, -1.5E-3);
    return value;
  }
</script>

{#if shown && use(0XaB)}
  {@const local = 1E3}
  <p title={0xffn} data-a="a {0B11} b" class:on={use(0xAB)} style:color={use(`${0Xab}`) ? local : null}>{-1.5E-3}</p>
{:else}
  <button onclick={() => { read(); use(0XaB); }}>{use(1E3)}</button>
{/if}
{#if shown && use(0xffn)}
  {@const local = 0B11}
  <p title={0xAB} data-a="a {`${0Xab}`} b" class:on={use(-1.5E-3)} style:color={use(0XaB) ? local : null}>{1E3}</p>
{:else}
  <button onclick={() => { read(); use(0xffn); }}>{use(0B11)}</button>
{/if}
<p title={0XaB} data-b="{0XaB}">{0XaB}</p>
<p title={1E3} data-b="{1E3}">{1E3}</p>
<p title={0xffn} data-b="{0xffn}">{0xffn}</p>
<p title={0B11} data-b="{0B11}">{0B11}</p>
<p title={0xAB} data-b="{0xAB}">{0xAB}</p>
<p title={`${0Xab}`} data-b="{`${0Xab}`}">{`${0Xab}`}</p>
<p title={-1.5E-3} data-b="{-1.5E-3}">{-1.5E-3}</p>
{#each [0xAB] as item (use(item, `${0Xab}`))}
  {item}
{/each}
{#key -1.5E-3}<i></i>{/key}
{#await Promise.resolve(0XaB) then result}{result}{/await}
{#snippet row(value: unknown, more = 1E3)}{value}{more}{/snippet}
{@render row(0xffn)}
{@html 0B11}
<p {...{ title: String(0xAB) }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>

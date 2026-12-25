<script module lang="ts">
  export const inModule = [12345, 0xABCDEF, 1234567.1234567, 1_2345n, 0b10101, 1_234, -123456, `${123456}`];
</script>
<script lang="ts">
  const name = 'x';
  let { shown }: { shown: boolean } = $props();
  const all = $derived([12345, 0xABCDEF, 1234567.1234567, 1_2345n, 0b10101, 1_234, -123456, `${123456}`]);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = 12345) {
    use(12345, 0xABCDEF, 1234567.1234567, 1_2345n, 0b10101, 1_234, -123456, `${123456}`);
    return value;
  }
</script>

{#if shown && use(12345)}
  {@const local = 0xABCDEF}
  <p title={1234567.1234567} data-a="a {1_2345n} b" class:on={use(0b10101)} style:color={use(1_234) ? local : null}>{-123456}</p>
{:else}
  <button onclick={() => { read(); use(`${123456}`); }}>{use(12345)}</button>
{/if}
{#if shown && use(0xABCDEF)}
  {@const local = 1234567.1234567}
  <p title={1_2345n} data-a="a {0b10101} b" class:on={use(1_234)} style:color={use(-123456) ? local : null}>{`${123456}`}</p>
{:else}
  <button onclick={() => { read(); use(12345); }}>{use(0xABCDEF)}</button>
{/if}
<p title={12345} data-b="{12345}">{12345}</p>
<p title={0xABCDEF} data-b="{0xABCDEF}">{0xABCDEF}</p>
<p title={1234567.1234567} data-b="{1234567.1234567}">{1234567.1234567}</p>
<p title={1_2345n} data-b="{1_2345n}">{1_2345n}</p>
<p title={0b10101} data-b="{0b10101}">{0b10101}</p>
<p title={1_234} data-b="{1_234}">{1_234}</p>
<p title={-123456} data-b="{-123456}">{-123456}</p>
<p title={`${123456}`} data-b="{`${123456}`}">{`${123456}`}</p>
{#each [1234567.1234567] as item (use(item, 1_2345n))}
  {item}
{/each}
{#key 0b10101}<i></i>{/key}
{#await Promise.resolve(1_234) then result}{result}{/await}
{#snippet row(value: unknown, more = -123456)}{value}{more}{/snippet}
{@render row(`${123456}`)}
{@html 12345}
<p {...{ title: String(0xABCDEF) }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>

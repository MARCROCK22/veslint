<script module lang="ts">
  export const inModule = [`${'a'}`, `a${1}b`, `a${/* c */ 'b'}`];
</script>
<script lang="ts">
  const name = 'x', text: string = name, count = 1, value: unknown = 1;
  function tag(strings: TemplateStringsArray, ...values: unknown[]) { return strings.join(String(values)); }
  let { shown }: { shown: boolean } = $props();
  const all = $derived([`${text}`, `${'a'}`, `a${1}b`, `${name}`, `${value}`, `${count}`, `${text}a`, (`${text}`), `a${/* c */ 'b'}`, tag`${text}`]);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = `${text}`) {
    use(`${text}`, `${'a'}`, `a${1}b`, `${name}`, `${value}`, `${count}`, `${text}a`, (`${text}`), `a${/* c */ 'b'}`, tag`${text}`);
    return value;
  }
</script>

{#if shown && use(`${text}`)}
  {@const local = `${'a'}`}
  <p title={`a${1}b`} data-a="a {`${name}`} b" class:on={use(`${value}`)} style:color={use(`${count}`) ? local : null}>{`${text}a`}</p>
{:else}
  <button onclick={() => { read(); use((`${text}`)); }}>{use(`a${/* c */ 'b'}`)}</button>
{/if}
{#if shown && use(tag`${text}`)}
  {@const local = `${text}`}
  <p title={`${'a'}`} data-a="a {`a${1}b`} b" class:on={use(`${name}`)} style:color={use(`${value}`) ? local : null}>{`${count}`}</p>
{:else}
  <button onclick={() => { read(); use(`${text}a`); }}>{use((`${text}`))}</button>
{/if}
<p title={`${text}`} data-b="{`${text}`}">{`${text}`}</p>
<p title={`${'a'}`} data-b="{`${'a'}`}">{`${'a'}`}</p>
<p title={`a${1}b`} data-b="{`a${1}b`}">{`a${1}b`}</p>
<p title={`${name}`} data-b="{`${name}`}">{`${name}`}</p>
<p title={`${value}`} data-b="{`${value}`}">{`${value}`}</p>
<p title={`${count}`} data-b="{`${count}`}">{`${count}`}</p>
<p title={`${text}a`} data-b="{`${text}a`}">{`${text}a`}</p>
<p title={(`${text}`)} data-b="{(`${text}`)}">{(`${text}`)}</p>
<p title={`a${/* c */ 'b'}`} data-b="{`a${/* c */ 'b'}`}">{`a${/* c */ 'b'}`}</p>
<p title={tag`${text}`} data-b="{tag`${text}`}">{tag`${text}`}</p>
{#each [`a${/* c */ 'b'}`] as item (use(item, tag`${text}`))}
  {item}
{/each}
{#key `${text}`}<i></i>{/key}
{#await Promise.resolve(`${'a'}`) then result}{result}{/await}
{#snippet row(value: unknown, more = `a${1}b`)}{value}{more}{/snippet}
{@render row(`${name}`)}
{@html `${value}`}
<p {...{ title: String(`${count}`) }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>

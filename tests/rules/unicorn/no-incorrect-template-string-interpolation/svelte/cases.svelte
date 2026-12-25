<script module lang="ts">
  export const inModule = [`{this}`, `{unknown}`];
</script>
<script lang="ts">
  const name = 'x';
  function tag(strings: TemplateStringsArray) { return strings.join(''); }
  let { shown }: { shown: boolean } = $props();
  const all = $derived([`{name}`, `a $name} b`, `${name} {name.length}`, `{ name }`, `{this}`, `{unknown}`, tag`{name}`, '{name}']);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = `{name}`) {
    use(`{name}`, `a $name} b`, `${name} {name.length}`, `{ name }`, `{this}`, `{unknown}`, tag`{name}`, '{name}');
    return value;
  }
</script>

{#if shown && use(`{name}`)}
  {@const local = `a $name} b`}
  <p title={`${name} {name.length}`} data-a="a {`{ name }`} b" class:on={use(`{this}`)} style:color={use(`{unknown}`) ? local : null}>{tag`{name}`}</p>
{:else}
  <button onclick={() => { read(); use('{name}'); }}>{use(`{name}`)}</button>
{/if}
{#if shown && use(`a $name} b`)}
  {@const local = `${name} {name.length}`}
  <p title={`{ name }`} data-a="a {`{this}`} b" class:on={use(`{unknown}`)} style:color={use(tag`{name}`) ? local : null}>{'{name}'}</p>
{:else}
  <button onclick={() => { read(); use(`{name}`); }}>{use(`a $name} b`)}</button>
{/if}
<p title={`{name}`} data-b="{`{name}`}">{`{name}`}</p>
<p title={`a $name} b`} data-b="{`a $name} b`}">{`a $name} b`}</p>
<p title={`${name} {name.length}`} data-b="{`${name} {name.length}`}">{`${name} {name.length}`}</p>
<p title={`{ name }`} data-b="{`{ name }`}">{`{ name }`}</p>
<p title={`{this}`} data-b="{`{this}`}">{`{this}`}</p>
<p title={`{unknown}`} data-b="{`{unknown}`}">{`{unknown}`}</p>
<p title={tag`{name}`} data-b="{tag`{name}`}">{tag`{name}`}</p>
<p title={'{name}'} data-b="{'{name}'}">{'{name}'}</p>
{#each [`${name} {name.length}`] as item (use(item, `{ name }`))}
  {item}
{/each}
{#key `{this}`}<i></i>{/key}
{#await Promise.resolve(`{unknown}`) then result}{result}{/await}
{#snippet row(value: unknown, more = tag`{name}`)}{value}{more}{/snippet}
{@render row('{name}')}
{@html `{name}`}
<p {...{ title: String(`a $name} b`) }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>

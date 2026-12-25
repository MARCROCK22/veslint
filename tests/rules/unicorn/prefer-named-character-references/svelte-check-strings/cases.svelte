<script module lang="ts">
  export const inModule = ['&#169;', '&copy; &#x1F929;', '&#169'];
</script>
<script lang="ts">
  const name = 'x';
  function tag(strings: TemplateStringsArray) { return strings.join(''); }
  let { shown }: { shown: boolean } = $props();
  const all = $derived(['&#169;', `&#160;${name}&#xA0;`, '&copy; &#x1F929;', '&#169', tag`&#8212;`]);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = '&#169;') {
    use('&#169;', `&#160;${name}&#xA0;`, '&copy; &#x1F929;', '&#169', tag`&#8212;`);
    return value;
  }
</script>

{#if shown && use('&#169;')}
  {@const local = `&#160;${name}&#xA0;`}
  <p title={'&copy; &#x1F929;'} data-a="a {'&#169'} b" class:on={use(tag`&#8212;`)} style:color={use('&#169;') ? local : null}>{`&#160;${name}&#xA0;`}</p>
{:else}
  <button onclick={() => { read(); use('&copy; &#x1F929;'); }}>{use('&#169')}</button>
{/if}
<p title={'&#169;'} data-b="{'&#169;'}">{'&#169;'}</p>
<p title={`&#160;${name}&#xA0;`} data-b="{`&#160;${name}&#xA0;`}">{`&#160;${name}&#xA0;`}</p>
<p title={'&copy; &#x1F929;'} data-b="{'&copy; &#x1F929;'}">{'&copy; &#x1F929;'}</p>
<p title={'&#169'} data-b="{'&#169'}">{'&#169'}</p>
<p title={tag`&#8212;`} data-b="{tag`&#8212;`}">{tag`&#8212;`}</p>
{#each [tag`&#8212;`] as item (use(item, '&#169;'))}
  {item}
{/each}
{#key `&#160;${name}&#xA0;`}<i></i>{/key}
{#await Promise.resolve('&copy; &#x1F929;') then result}{result}{/await}
{#snippet row(value: unknown, more = '&#169')}{value}{more}{/snippet}
{@render row(tag`&#8212;`)}
{@html '&#169;'}
<p {...{ title: String(`&#160;${name}&#xA0;`) }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>

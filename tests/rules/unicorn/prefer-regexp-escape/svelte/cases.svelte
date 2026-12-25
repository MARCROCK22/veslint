<script module lang="ts">
  import escapeStringRegexp from 'escape-string-regexp';
  import { escapeRegExp } from 'lodash';
  const text: string = 'x';
  export const inModule = [escapeStringRegexp(text), escapeRegExp(text), text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), escapeStringRegexp(), text.replace(/[.*+?^$]/g, '\\$&')];
</script>
<script lang="ts">
  import * as lodash from 'lodash-es';
  const other_: string = 'x';
  let { shown }: { shown: boolean } = $props();
  const all = $derived([escapeStringRegexp(text), escapeRegExp(text), lodash.escapeRegExp(text), text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), escapeStringRegexp(), text.replace(/[.*+?^$]/g, '\\$&')]);
  function use(...values: unknown[]) {
    return [all, values].length > 0;
  }
  function read(value = escapeStringRegexp(text)) {
    use(escapeStringRegexp(text), escapeRegExp(text), lodash.escapeRegExp(text), text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), escapeStringRegexp(), text.replace(/[.*+?^$]/g, '\\$&'));
    return value;
  }
</script>

{#if shown && use(escapeStringRegexp(text))}
  {@const local = escapeRegExp(text)}
  <p title={lodash.escapeRegExp(text)} data-a="a {text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')} b" class:on={use(escapeStringRegexp())} style:color={use(text.replace(/[.*+?^$]/g, '\\$&')) ? local : null}>{escapeStringRegexp(text)}</p>
{:else}
  <button onclick={() => { read(); use(escapeRegExp(text)); }}>{use(lodash.escapeRegExp(text))}</button>
{/if}
<p title={escapeStringRegexp(text)} data-b="{escapeStringRegexp(text)}">{escapeStringRegexp(text)}</p>
<p title={escapeRegExp(text)} data-b="{escapeRegExp(text)}">{escapeRegExp(text)}</p>
<p title={lodash.escapeRegExp(text)} data-b="{lodash.escapeRegExp(text)}">{lodash.escapeRegExp(text)}</p>
<p title={text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')} data-b="{text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}">{text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}</p>
<p title={escapeStringRegexp()} data-b="{escapeStringRegexp()}">{escapeStringRegexp()}</p>
<p title={text.replace(/[.*+?^$]/g, '\\$&')} data-b="{text.replace(/[.*+?^$]/g, '\\$&')}">{text.replace(/[.*+?^$]/g, '\\$&')}</p>
{#each [text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')] as item (use(item, escapeStringRegexp()))}
  {item}
{/each}
{#key text.replace(/[.*+?^$]/g, '\\$&')}<i></i>{/key}
{#await Promise.resolve(escapeStringRegexp(text)) then result}{result}{/await}
{#snippet row(value: unknown, more = escapeRegExp(text))}{value}{more}{/snippet}
{@render row(lodash.escapeRegExp(text))}
{@html text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}
<p {...{ title: String(escapeStringRegexp()) }}></p>
<p title="0XaB 1E3 no ... \u00A0   \x41">0XaB 12345 no ... -> \u00A0   \x41</p>

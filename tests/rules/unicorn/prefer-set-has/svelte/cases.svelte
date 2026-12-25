<script module lang="ts">
  const shared = ['a', 'é😀'];
  export const isShared = (value: string) => shared.includes(value);
</script>

<script lang="ts">
  const own: string[] = ['a'];
  const isOwn = (value: string) => own.includes(value);
  const inTemplate = ['a'];
  const once = ['a'];
  const inHandler = ['a'];
  const inEach = ['a'];
  export const exported = ['a'];
  const isExported = (value: string) => exported.includes(value) && shared.includes(value);
</script>

<p title={String(isOwn('ñ'))}>{inTemplate.includes('a')}{inTemplate.includes('b')}</p>
{#if once.includes('a')}a{/if}
<button onclick={() => inHandler.includes('a')}>b</button>
{#each ['a'] as x}{inEach.includes(x)}{/each}

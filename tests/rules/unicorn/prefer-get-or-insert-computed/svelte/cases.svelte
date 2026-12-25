<script module lang="ts">
  export const cache = new Map<string, string[]>();
  cache.getOrInsert('é😀', new Array<string>());
</script>

<script lang="ts">
  const create = (key: string) => [key];
  const key = 'ñ';
  const value = cache.getOrInsert(key, create(key));
</script>

<p title={String(cache.getOrInsert(key, create('a')))}>ñ {cache.getOrInsert(key, create(key))}</p>
<button onclick={() => cache.getOrInsert(key, create(key))}>{value}</button>
{#each cache.getOrInsert(key, create(key)) as x}{x}{/each}

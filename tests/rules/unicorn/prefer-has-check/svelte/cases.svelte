<script module lang="ts">
  const shared = new Map<string, object>([['é😀', {}]]);
  export const has = shared.get('a') !== undefined;
</script>

<script lang="ts">
  const parameters = new URLSearchParams('?ñ');
  const missing = parameters.get('a') === null;
  const lists = new Map<string, number[]>();
  if (lists.get('a')) {}
</script>

<p title={String(parameters.get('ñ') !== null)}>ñ {shared.get('b') == null}</p>
{#if lists.get('a')}a{:else if lists.get('b') !== undefined}b{/if}
{#each [1] as x}{lists.get(String(x)) === undefined ? 1 : 2}{/each}

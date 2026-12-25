<script module lang="ts">
  export const parse = (query: string) => query.split('&').map(pair => pair.split('='));
</script>

<script lang="ts">
  let { query }: { query: string } = $props();
  const params = Object.fromEntries(query.split('&').map(pair => pair.split('=')));
</script>

{#each query.split('&').map(pair => pair.split('=')) as [name, value]}
  <a title={name} href="/">{value}</a>
{/each}
{JSON.stringify(params)}
{new Map(query.split('&').map(pair => pair.split('=') as [string, string])).size}

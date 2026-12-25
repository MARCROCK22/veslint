<script module lang="ts">
  /* global fetch, Request */
  export const first = fetch('a', {});
</script>
<script lang="ts">
  const url: string = 'a';
  let known = new Request(url, {
    method: 'GET',
    cache: 'reload',
  });
  const load = () => fetch(known, { method: 'GET' });
</script>
<button onclick={() => fetch(url, {})}>a</button>
<button onclick={() => fetch(url, { method: 'GET', cache: 'reload' })}>a</button>
{#await fetch(known, { body: undefined }) then response}
  {response.status} {load()}
{/await}

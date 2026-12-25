<script module lang="ts">
  export const first = new Response('a', { status: 204 });
</script>
<script lang="ts">
  const status = 100;
  let response = new Response(null, { status });
</script>
<button onclick={() => { response = new Response('a', { status: 204 }); }}>a</button>
<button onclick={() => Response.redirect('/a', 200)}>{Response.json({}, { status: 700 })}</button>
{#if response.ok}
  {new Response(`a`, { status: 304 }).status}
{/if}

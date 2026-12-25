<script module lang="ts">
  const shared: Record<string, string> = {};
  export const has = (key: string) => key in shared;
</script>

<script lang="ts">
  const key = 'é😀'.trim();
  if (shared[key]) { }
  const missing = !shared[key];
</script>

<p title={key in shared ? 'a' : 'b'}>ñ {!shared[key]}</p>
<button onclick={() => { if (shared[key]) shared[key] = 'a'; }}>😀</button>
{#if shared[key]}<i>{shared[key]}</i>{/if}
{#if key in shared}a{/if}

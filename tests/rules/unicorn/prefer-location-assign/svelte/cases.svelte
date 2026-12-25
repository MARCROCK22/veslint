<script module lang="ts">
  export const go = (url: string) => { location.href = url; };
  const target = location;
</script>
<script lang="ts">
  const url = '/a';
  location.href = url;
  window.location.href = url;
  target.href = url;
</script>
<button onclick={() => { location.href = url; }}>a</button>
<button onclick={() => (location.href = url)}>{location.href = url}</button>
{#if url}
  {@const page = window.location}
  {page.href = url}
{/if}

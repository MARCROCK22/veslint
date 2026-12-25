<script module lang="ts">
  export const isSecure = (url: URL) => url.protocol === 'https';
</script>

<script lang="ts">
  const url = new URL('https://example.com');
  const known = ['https', 'http:'].includes(url.protocol);
</script>

{#if url.protocol === 'https'}
  <a title={new Set(['https']).has(url.protocol) ? 'a' : 'b'} href="/">{known} {url.protocol !== 'http'}</a>
{/if}

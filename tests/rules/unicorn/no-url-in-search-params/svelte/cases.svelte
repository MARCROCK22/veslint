<script module lang="ts">
  export const fromHref = (url: URL) => new URLSearchParams(url.href);
</script>

<script lang="ts">
  const url = new URL('https://example.com');
  const params = new URLSearchParams(location.href);
</script>

<a title={new URLSearchParams('https://example.com/?a=1').get('a')} href="/">
  {params}
  {new URLSearchParams(url.href)}
</a>
{#if new URLSearchParams(url['href'])}yes{/if}

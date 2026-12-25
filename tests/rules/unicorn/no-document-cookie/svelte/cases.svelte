<script module lang="ts">
  /* global document, window */
  export const a = () => { document.cookie = 'a=b'; };
  const page = window.document;
</script>
<script lang="ts">
  document.cookie = 'a=b';
  page.cookie = 'a=b';
</script>
<button onclick={() => (document.cookie = 'a=b')}>{document.cookie}</button>
{#if page}
  {@const last = [document.cookie = 'a=b']}
  {@const parenthesized = (document.cookie = 'a=b')}
  {last} {parenthesized}
{/if}

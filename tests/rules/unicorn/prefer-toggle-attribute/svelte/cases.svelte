<script module lang="ts">
  let element = document.body;
  let condition = true;
  if (condition) element.setAttribute('hidden', ''); else element.removeAttribute('hidden');
</script>
<script lang="ts">
  if (element.hasAttribute('hidden')) {
    element.removeAttribute('hidden');
  } else {
    element.setAttribute('hidden', '');
  }
  const store = { setAttribute(a: string, b: string) {}, removeAttribute(a: string) {} };
  condition ? store.setAttribute('hidden', '') : store.removeAttribute('hidden');
</script>
<button onclick={() => condition ? element.setAttribute('hidden', '') : element.removeAttribute('hidden')}>a</button>
<button onclick={() => { if (condition) element.removeAttribute('a'); else element.setAttribute('a', ''); }}>a</button>
<button onclick={() => { element.hasAttribute('a') ? element.removeAttribute('a') : element.setAttribute('a', ''); }}>a</button>
{#if condition}
  {@const last = condition ? element.setAttribute('a', '') : element.removeAttribute('a')}
  {last} {condition ? element.setAttribute('a', '') : element.removeAttribute('a')}
{/if}

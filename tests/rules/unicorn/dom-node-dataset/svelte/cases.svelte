<script module lang="ts">
  const early = document.body.getAttribute('data-early');
  document.body.setAttribute('data-a', 'b');
</script>
<script lang="ts">
  let element = document.body;
  element.setAttribute('data-foo-bar', 'a');
  element.removeAttribute('data-foo-bar');
  const has = element.hasAttribute('data-foo');
  function read() {
    return element.getAttribute('data-foo');
  }
</script>
<button onclick={() => element.setAttribute('data-a', 'b')}>a</button>
<button onclick={() => { element.removeAttribute('data-a'); }}>a</button>
<button onclick={() => element?.removeAttribute('data-a')}>a</button>
{#if element.hasAttribute('data-a')}
  {@const value = element.getAttribute('data-b')}
  {value} {element.getAttribute('data-c')}
{/if}

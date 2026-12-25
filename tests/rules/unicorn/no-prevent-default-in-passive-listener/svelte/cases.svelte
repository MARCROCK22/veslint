<script module lang="ts">
  window.addEventListener('wheel', event => { event.preventDefault(); }, {passive: true});
</script>
<script lang="ts">
  const button = document.createElement('button');
  function handler(event: Event) { event.preventDefault(); }
  button.addEventListener('touchstart', handler, {passive: true});
  button.addEventListener('touchmove', function (event) { event.preventDefault(); }, {passive: true});
</script>
<button onclick={() => { button.addEventListener('wheel', event => event.preventDefault(), {passive: true}); }}>a</button>
{button.addEventListener('wheel', event => { event.preventDefault(); }, {passive: true})}

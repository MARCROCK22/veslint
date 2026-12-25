<script module lang="ts">
  window.addEventListener('wheel', event => { console.log(event); });
</script>
<script lang="ts">
  const button = document.createElement('button');
  function handler(event: Event) { console.log(event); }
  button.addEventListener('touchstart', handler);
  button.addEventListener('touchmove', () => {}, {capture: true});
  button.addEventListener('touchmove', event => { event.preventDefault(); });
</script>
<button onclick={() => { button.addEventListener('wheel', () => {}); }}>a</button>
{button.addEventListener('wheel', () => {}, true)}

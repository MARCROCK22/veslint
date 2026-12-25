<script module lang="ts">
  window.removeEventListener('resize', () => {});
</script>
<script lang="ts">
  const button = document.createElement('button');
  const handler = () => {};
  button.removeEventListener('click', handler);
  button.removeEventListener('click', handler.bind(button));
  button.removeEventListener('click', function () {});
</script>
<button onclick={() => { button.removeEventListener('focus', () => {}); }}>a</button>
{button.removeEventListener('focus', handler.bind(null))}

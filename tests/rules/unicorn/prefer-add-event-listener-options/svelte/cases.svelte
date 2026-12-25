<script module lang="ts">
  window.addEventListener('resize', () => {}, true);
</script>
<script lang="ts">
  const button = document.createElement('button');
  button.addEventListener('click', () => {}, false);
  button.removeEventListener('click', () => {}, true);
</script>
<button onclick={() => { button.addEventListener('focus', () => {}, true); }}>a</button>
{button.addEventListener('focus', () => {}, false)}

<script module lang="ts">
  window.onresize = () => {};
  document.body.onclick = null;
</script>
<script lang="ts">
  const button = document.createElement('button');
  button.onclick = () => {};
  button.onclick = undefined;
  window.onbeforeunload = () => 'text';
  const assigned = (button.onkeydown = () => {});
</script>
<button onclick={() => { button.onclick = () => {}; }}>a</button>
<button onclick={() => (button.onclick = () => {})}>a</button>
{#if button}
  {@const last = [button.onkeyup = () => {}]}
  {@const parenthesized = (button.onkeypress = () => {})}
  {last} {parenthesized} {button.onfocus = () => {}}
{/if}

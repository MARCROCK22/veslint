<script module lang="ts">
  const child = document.createElement('a');
  document.body.removeChild(child);
</script>
<script lang="ts">
  let parent = document.body;
  parent.removeChild(child);
  child.parentNode!.removeChild(child);
  child.parentNode?.removeChild(child);
  const removed = parent.removeChild(child);
</script>
<button onclick={() => parent.removeChild(child)}>a</button>
<button onclick={() => { parent.removeChild(child); }}>a</button>
<button onclick={() => { child.parentNode?.removeChild(child); }}>a</button>
{#if parent}
  {@const last = parent.removeChild(child)}
  {last} {parent.removeChild(child)}
{/if}

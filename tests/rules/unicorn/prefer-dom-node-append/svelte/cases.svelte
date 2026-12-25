<script module lang="ts">
  const child = document.createElement('a');
  document.body.appendChild(child);
</script>
<script lang="ts">
  let parent = document.body;
  parent.appendChild(child);
  const added = parent.appendChild(child);
  parent.appendChild(child).appendChild(child);
</script>
<button onclick={() => parent.appendChild(child)}>a</button>
<button onclick={() => { parent.appendChild(child); }}>a</button>
<button onclick={() => { parent?.appendChild(child); }}>a</button>
{#if parent}
  {@const last = parent.appendChild(child)}
  {last} {parent.appendChild(child)}
{/if}

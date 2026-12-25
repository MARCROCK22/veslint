<script module lang="ts">
  const child = document.createElement('a');
  document.body.insertBefore(child, null);
</script>
<script lang="ts">
  let parent = document.body;
  let other = document.createElement('b');
  const none = null;
  parent.replaceChild(child, other);
  parent.insertBefore(child, other);
  parent.insertBefore(child, none);
  parent.insertBefore(child, parent.firstChild);
  parent.insertAdjacentText('beforebegin', 'a');
  while (parent.firstChild) parent.firstChild.remove();
</script>
<button onclick={() => parent.replaceChild(child, other)}>a</button>
<button onclick={() => { parent.replaceChild(child, other); }}>a</button>
<button onclick={() => { parent.insertBefore(child, null); }}>a</button>
<button onclick={() => { parent.insertAdjacentElement('beforeend', child); }}>a</button>
{#if parent}
  {@const last = parent.insertBefore(child, other)}
  {last} {parent.insertBefore(child, parent.firstChild)}
{/if}

<script module lang="ts">
  const early = 'a';
  document.querySelector(`[id="${early}"]`);
</script>
<script lang="ts">
  let element = document.body;
  let id = 'a';
  element.querySelectorAll(`a[id=${id}]`);
  element.closest(`#${id}`);
</script>
<button onclick={() => element.matches(`[id=${id}]`)}>a</button>
<button onclick={() => { element.querySelector(`[id=${CSS.escape(id)}]`); }}>a</button>
{#if element.matches(`[id="${id}"]`)}
  {@const found = element.querySelector(`[id="${id}"][a="${early}"]`)}
  {found}
{/if}

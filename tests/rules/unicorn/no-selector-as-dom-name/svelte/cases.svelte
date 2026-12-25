<script module lang="ts">
  document.body.classList.add('.a');
</script>
<script lang="ts">
  let element = document.body;
  let name = 'a';
  element.classList.toggle(`.${name}`);
  const found = document.getElementById('#a');
</script>
<button onclick={() => element.classList.add('.a', '#b')}>a</button>
<button onclick={() => { element.classList.remove('.a'); }}>a</button>
{#if element.classList.contains('.a')}
  {@const items = element.getElementsByClassName('.a')}
  {items} {document.getElementById(`#${name}`)}
{/if}

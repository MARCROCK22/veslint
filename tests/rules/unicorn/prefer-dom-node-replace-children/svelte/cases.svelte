<script module lang="ts">
  document.body.innerHTML = '';
  while (document.body.firstChild) document.body.removeChild(document.body.firstChild);
</script>
<script lang="ts">
  let element = document.body;
  let anything: any = element;
  element.innerHTML = '';
  element.replaceChildren();
  element.append('a');
  while (element.firstChild) {
    element.firstChild.remove();
  }
</script>
<button onclick={() => { element.innerHTML = ''; }}>a</button>
<button onclick={() => element.innerHTML = ''}>a</button>
<button onclick={() => { element.replaceChildren(); element.append('a'); }}>a</button>
<button onclick={() => { anything.innerHTML = ''; }}>a</button>
{#if element}
  {(element.innerHTML = '')}
{/if}

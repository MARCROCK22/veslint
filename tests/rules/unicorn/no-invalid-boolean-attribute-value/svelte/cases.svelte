<script module lang="ts">
  /* global document */
  const early = document.createElement('input');
  early.setAttribute('disabled', 'false');
</script>
<script lang="ts">
  let element: HTMLInputElement = early;
  const no = false;
  element.setAttribute('checked', 'true');
  element.setAttribute('checked', String(no));
  document.querySelector('button')!.setAttribute('disabled', 'false');
</script>
<button onclick={() => element.setAttribute('disabled', 'false')}>a</button>
<button onclick={() => { early.setAttribute('required', 'true'); }}>a</button>
{#if element}
  {@const video = document.createElement('video')}
  {video.setAttribute('loop', 'true')} {element.setAttribute('disabled', 'false')}
{/if}

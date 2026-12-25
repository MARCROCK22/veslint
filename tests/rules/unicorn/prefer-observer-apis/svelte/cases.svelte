<script module lang="ts">
  export const listen = (element: HTMLElement) => window.addEventListener('resize', () => element.offsetWidth);
  const handler = () => innerWidth;
</script>
<script lang="ts">
  declare const element: HTMLElement, size: { offsetWidth: number };
  window.addEventListener('resize', () => element.offsetWidth);
  window.addEventListener('scroll', () => element.getBoundingClientRect());
  window.addEventListener('resize', () => size.offsetWidth);
  window.addEventListener('resize', handler);
</script>
<button onclick={() => window.addEventListener('resize', () => element.offsetWidth)}>a</button>
<button onclick={() => window.addEventListener('resize', () => size.offsetWidth)}>a</button>
<svelte:window onresize={() => element.offsetWidth} />
{#if element}
  {@const last = window.addEventListener('scroll', () => element.clientWidth)}
  {last}
{/if}

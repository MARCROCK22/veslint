<script module lang="ts">
  export function reset(element: HTMLElement) {
    element.style.transition = 'all 1s';
  }
</script>

<script lang="ts">
  let { element }: { element: HTMLElement } = $props();

  element.style.setProperty('transition', 'all');
</script>

<div style="transition: all" onclick={() => (element.style.transition = 'all')}>
  {element.style.setProperty('transition-property', 'opacity, all')}
</div>

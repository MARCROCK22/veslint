<script module lang="ts">
  export function paint(element: HTMLElement) {
    element.style.setProperty('backgroundColor', 'red');
  }
</script>

<script lang="ts">
  let { element }: { element: HTMLElement } = $props();
  element.style.setProperty('color', 'red !important');
</script>

<button onclick={() => element.style.setProperty("fontSize", '1px')}>
  {element.style.setProperty('color', 'red', '!important')}
</button>

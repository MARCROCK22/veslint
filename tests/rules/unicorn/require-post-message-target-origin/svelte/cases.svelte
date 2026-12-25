<script module lang="ts">
  export const send = () => window.postMessage(1);
</script>
<script lang="ts">
  declare const port: MessagePort, frame: HTMLIFrameElement;
  window.postMessage(1);
  window.postMessage(1, { transfer: [] });
  port.postMessage(1);
  frame.contentWindow?.postMessage(1, {});
</script>
<button onclick={() => window.postMessage(1)}>a</button>
<button onclick={() => {
  window.parent.postMessage(1, {
    transfer: [],
  });
}}>a</button>
{#if port}
  {@const last = window.postMessage(1)}
  {last} {port.postMessage(1)}
{/if}

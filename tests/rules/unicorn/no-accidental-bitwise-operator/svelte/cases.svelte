<script module lang="ts">
  export const read = (node: any) => node & node.child;
</script>
<script lang="ts">
  let { node, options }: { node: any; options: any } = $props();
  /* ñ 😀 */ const all = options | {};
</script>
{#if node & node.child}{options | ''}{/if}
<p title={options | 'a' && 'b'} {...options | {}}>{all}</p>

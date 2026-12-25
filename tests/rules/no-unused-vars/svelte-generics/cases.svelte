<script lang="ts" generics="First, Second extends string, /* kept */ Third = First, Used, Fourth /* after */, Last">
  let { value }: { value: Used } = $props();
</script>
{value}

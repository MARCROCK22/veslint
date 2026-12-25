<docs>  </docs>
<!-- a comment that is longer than the lines after it, so that their columns are in it too -->
<script setup lang="ts">
const a = 1; console.log(a);
  const emit = defineEmits<{ some: [] }>();
  const props = defineProps<{ b: string }>();
emit('some'); props;
</script>
<template><p>{{ a }}</p></template>

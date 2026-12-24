<script setup lang="ts">
const { d = 1, c = d } = defineProps<{ d?: number; c?: number }>();
const options = { f: 1, e: 2 };
defineExpose({ h: 1, g: 2 });
</script>
<template>
  <!-- Not reported: the rule does not visit the template. -->
  <p :class="{ b: options, a: c }">{{ { l: 1, k: 2 } }}</p>
</template>

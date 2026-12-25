<script setup lang="ts" generic="T extends string, U = T">
defineProps<{ a: T; b: U }>();
</script>
<template>
  <p :a="1 as T">{{ x }}</p>
</template>

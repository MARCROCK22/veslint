<script setup lang="ts">
const { text } = defineProps<{ text: string }>();
function read(...all: unknown[]) {
  return String(all);
}
</script>
<template>
  <button @click="read()
text.search(/x/) !== -1"></button>
  <i v-if="text.match(/ñ 😀/)"></i>
</template>

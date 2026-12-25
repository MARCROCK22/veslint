<script lang="ts">
export const inModule = [...Array(3).keys()];
</script>
<script setup lang="ts">
const props = defineProps<{ length: number }>();
const range = Array.from(Array(props.length).keys());
</script>
<template>
  <p v-for="index in [...Array(length).keys()]" :key="index" :title="String([...Array(3).keys()])">ñ 😀 {{ [...Array(length).keys()] }}{{ range }}</p>
</template>

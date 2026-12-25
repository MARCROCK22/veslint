<script lang="ts">
export const first = 'a,b'.split(',')[0];
</script>
<script setup lang="ts">
const { text } = defineProps<{ text: string }>();
const [head, tail] = text.split(' ');
</script>
<template>
  <p :title="text.split(',')[1]" @click="text.split(',').at(1)">ñ 😀 {{ head }}{{ tail }}{{ text.split(',')[0] }}</p>
</template>

<script lang="ts">
const shared = [1, 2];
export const inModule = shared[shared.length - 1];
</script>
<script setup lang="ts">
const { items, text } = defineProps<{ items: number[]; text: string }>();
const last = items.slice(-1)[0];
const letter = text.charAt(text.length - 1);
</script>
<template>
  <p :title="String(shared[shared.length - 1])" @click="items.slice(-1).pop()">ñ 😀 {{ last }}{{ letter }}{{ items[items.length - 1] }}{{ text.substring(0, 1) }}</p>
</template>

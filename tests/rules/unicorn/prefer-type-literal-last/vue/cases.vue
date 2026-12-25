<script lang="ts">
export type Known = { a: 'ñ 😀' } | string;
</script>
<script setup lang="ts">
const { value } = defineProps<{ value: { a: string } | string; other?: string | { a: string } }>();
type Local = { a: string } | /* why */ number;
const local = value as unknown as Local;
</script>
<template>
  <p :title="(value as { a: string } | string) as string">{{ value }}{{ local }}</p>
</template>

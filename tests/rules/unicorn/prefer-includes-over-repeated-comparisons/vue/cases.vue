<script lang="ts">
export const isKnown = (kind: string) => kind === 'a' || kind === 'b' || kind === 'c';
</script>
<script setup lang="ts">
const { kind } = defineProps<{ kind: string }>();
const known = kind !== 'a' && kind !== 'b' && kind !== 'c';
</script>
<template>
  <p v-if="kind === 'a' || kind === 'b' || kind === 'c'">ñ 😀 {{ known }}{{ kind !== 'a' && kind !== 'b' && kind !== 'c' }}</p>
</template>

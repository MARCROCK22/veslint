<script lang="ts">
export const known = new Date().getTime();
</script>
<script setup lang="ts">
const { types } = defineProps<{ types: Record<string, typeof Date> }>();
const time = new Date().getTime();
const made = new types['ñ 😀']();
</script>
<template>
  <p :title="new Date().toString()">{{ time }}{{ made }}{{ new types['a']().getTime() }}</p>
</template>

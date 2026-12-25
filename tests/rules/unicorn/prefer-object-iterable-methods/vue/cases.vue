<script lang="ts">
const names = { é: '😀' };
for (const ñ of Object.keys(names)) console.log('é😀', names[ñ as 'é']);
export const keys = Object.entries(names).map(([key, value]) => key);
</script>
<script setup lang="ts">
const props = defineProps<{ object: Record<string, number> }>();
const own = Object.keys(props.object).map(key => props.object[key]);
for (const key of Object.keys(props.object)) { console.log(key, props.object[key]); }
</script>
<template>
  <p :title="Object.keys(object).map(key => object[key]).join()">ñ {{ Object.entries(object).map(([key, value]) => value) }}</p>
</template>

<script lang="ts">
export const first = [] instanceof Array;
</script>
<template>
  <p v-for="item of expected === value instanceof Function ? [1] : []" :key="item"></p>
  <button @click="ready
value instanceof Function === ready" @focus="read(expected === value instanceof Function)"></button>
  <p v-for="item of value instanceof Function in value ? [1] : []" :key="item"></p>
</template>
<script setup lang="ts">
const { value, expected } = defineProps<{ value: object; expected: boolean }>();
const ready = value instanceof Function;
const read = (...values: unknown[]) => values;
</script>

<template>
  <div v-if="value instanceof Error">{{ value instanceof Map }}{{ value instanceof Set }}</div>
  <div :a="value instanceof Element" @click="value instanceof Error; value instanceof Promise"></div>
  <div v-for="item in value instanceof window.Error ? [value.message] : []" :key="item"></div>
</template>
<script lang="ts">
export default {
  props: ['value'],
  methods: { check: (value: unknown) => value instanceof Error || value instanceof Date },
};
</script>

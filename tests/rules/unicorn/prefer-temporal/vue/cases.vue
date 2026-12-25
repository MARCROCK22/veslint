<script lang="ts">
export const created = new Date();
export const parsed = Date.parse('2024-01-01');
</script>

<script setup lang="ts">
const started = Date.now();
const later = new Date(started);
const day = later.getDate();
</script>

<template>
  <p @click="() => { later.setTime(0); }">{{ new Date() }} {{ Date.now() }} {{ later.getTime() }} {{ day }}</p>
  <p :title="new Date(0).toISOString()" />
</template>

<script setup vapor lang="ts">
import { ref } from "vue";

export const shared = 1;
const count = ref(shared);
</script>

<template>
  <div>{{ count }}</div>
</template>

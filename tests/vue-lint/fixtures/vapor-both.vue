<script lang="ts">
export const shared = 1;
</script>
<script setup vapor lang="ts">
import { ref } from 'vue';
const count = ref(shared);
</script>
<template>
  <div>{{ count }}</div>
</template>

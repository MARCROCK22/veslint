<script lang="ts">
import { defineComponent } from 'vue';
globalThis.a = 1;
init();
export default defineComponent({ setup() { init(); } });
</script>
<template>
  <p @click="init()">{{ init() }}</p>
</template>

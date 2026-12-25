<template>
  <div>{{ count }}</div>
  <my-panel />
</template>

<script vapor lang="ts">
import { ref } from 'vue';
import MyPanel from './single-script.vue';
import Unused from './both-scripts.vue';
const count = ref(0);
const unused = 1;
</script>

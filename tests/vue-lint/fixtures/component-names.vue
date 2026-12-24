<script setup lang="ts">
import { myPanel } from './util';
import MyPanel from './single-script.vue';
import ByIs from './both-scripts.vue';
import inComponent from './bom.vue';
import Font from './crlf.vue';
import type Typed from './types.vue';
const typed = 1;
</script>

<template>
  <my-panel />
  <tr is="vue:by-is" />
  <component is="vue:in-component" />
  <div is="font" />
  <typed />
</template>

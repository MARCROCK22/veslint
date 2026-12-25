<script setup lang="ts">
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const data = require('./a.json');
</script>

<template>
  <pre>{{ data }}</pre>
</template>

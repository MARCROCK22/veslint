<script lang="ts">
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
</script>

<script setup lang="ts">
import { readFileSync } from 'node:fs';
const data = require('./a.json');
const more = JSON.parse(readFileSync('./b.json', 'utf8'));
const relative = JSON.parse(readFileSync(new URL('./c.json', import.meta.url), 'utf8'));
</script>

<template>
  <pre>{{ data }} {{ more }} {{ relative }} {{ (() => { const x = JSON.parse(readFileSync('./b.json', 'utf8')); return x; })() }}</pre>
</template>

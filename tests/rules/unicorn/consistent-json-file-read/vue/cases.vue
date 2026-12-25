<script lang="ts">
import { readFileSync } from 'node:fs';
export const load = (file: string) => JSON.parse(readFileSync(file) as never) ?? JSON.parse(readFileSync(file));
</script>

<script setup lang="ts">
const file = 'a.json';
const buffer = readFileSync(file);
const data = JSON.parse(buffer);
const templateBuffer = readFileSync(file);
</script>

<template>
  <pre :title="JSON.parse(readFileSync(file, null))">{{ data }} {{ JSON.parse(readFileSync(file)) }} {{ JSON.parse(templateBuffer) }}</pre>
</template>

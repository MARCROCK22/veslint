<script lang="ts">
export function valid(input: string): boolean {
  try {
    new URL(input);
    return true;
  } catch {
    return false;
  }
}
</script>

<script setup lang="ts">
let isValid = false;
const input = 'a:b';
try {
  new URL(input);
  isValid = true;
} catch {
  isValid = false;
}
</script>

<template>
  <button @click="() => { try { new URL(input); isValid = true; } catch { isValid = false; } }">{{ isValid }}</button>
</template>

<script lang="ts">
try { JSON.parse(''); } catch (error: any) { error.message = 'a'; throw error; }
function parseA() {
  try { JSON.parse(''); } catch (error: any) {
    error.message += 'é';
    throw error;
  }
}
</script>
<script setup lang="ts">
try { JSON.parse(''); } catch (error: any) { error.message = 'a'; throw error; }
function parseB() {
  try { JSON.parse(''); } catch (error: any) {
    error.message += 'é';
    throw error;
  }
}
</script>
<template>
  <button @click="() => { try { JSON.parse(''); } catch (error) { error.message = 'c'; throw error; } }">a</button>
</template>

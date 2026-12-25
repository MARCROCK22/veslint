<script lang="ts">
const symbolsA = { [Symbol.iterator]: 1, async [Symbol.dispose]() {} };
class SymbolsA { [Symbol.dispose]() { return Promise.resolve(); } *[Symbol.asyncIterator]() {} }
</script>
<script setup lang="ts">
const symbolsB = { [Symbol.iterator]: 1, async [Symbol.dispose]() {} };
class SymbolsB { [Symbol.dispose]() { return Promise.resolve(); } *[Symbol.asyncIterator]() {} }
</script>
<template>
  <button @click="() => { class Inner { async [Symbol.dispose]() {} } }">a</button>
</template>

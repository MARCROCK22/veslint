<script lang="ts">
export const named = () => 1;
export function kept() { return 'ñ'; }
[1].map(function (value) { return value + 1; });
</script>
<script setup lang="ts">
function top() { return '😀'; }
let changed = () => 1;
changed = () => 2;
const typed: () => number = function () { return 1; };
const object = { a: function () { return 1; }, b: () => 2, c() { return 3; } };
[1].map(function (value) { return this ? value : 1; });
</script>
<template>
  <p :title="[1].map(function (value) { return value; }).join()">{{ [1].map(function (value) { return value; }) }}</p>
  <button @click="function () { top(); }">{{ typed() + changed() }}</button>
</template>

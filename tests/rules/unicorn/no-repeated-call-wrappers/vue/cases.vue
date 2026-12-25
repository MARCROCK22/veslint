<script lang="ts">
function size() { return 'ñ'; }
String(size()); String(size());
</script>
<script setup lang="ts">
const count = () => 1;
const total = Number(count()) + Number(count());
const shown = () => 1;
const first = String(shown());
const second = String(shown());
</script>
<template><p :title="String(shown())">{{ String(count()) }} {{ total }} {{ first }} {{ second }} 😀</p></template>

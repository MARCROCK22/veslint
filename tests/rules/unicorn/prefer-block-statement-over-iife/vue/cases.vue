<script lang="ts">
(() => { const text = 'ñ'; })();
</script>
<script setup lang="ts">
(function () { const text = '😀'; function inner() { return text; } inner(); })();
(function () { () => this; })();
</script>
<template><button @click="(() => { const a = 1; })()">ñ</button></template>

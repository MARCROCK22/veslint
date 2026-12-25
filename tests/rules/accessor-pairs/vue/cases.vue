<script lang="ts">
export default { computed: { a: { set(v: number) {} } }, set b(v: number) {} };
</script>
<script setup lang="ts">
const x = Object.defineProperty({}, 'a', { set(v) {} });
class Local { static set a(v: number) {} }
</script>
<template><p :title="{ set a(v) {} }">{{ x }}</p></template>

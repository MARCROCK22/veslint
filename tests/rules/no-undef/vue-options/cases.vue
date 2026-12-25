<template><p :a="missing">{{ missing2 }}</p></template>
<script lang="ts">
import { defineComponent } from 'vue';
export default defineComponent({ data() { return { a: missing as Missing }; } });
defineProps();
typeof missing;
</script>

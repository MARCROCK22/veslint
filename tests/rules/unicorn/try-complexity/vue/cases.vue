<script lang="ts">
export function outer(a: string) { try { return a ? 'ñ' : a || 'b'; } catch { return a; } }
</script>
<script setup lang="ts">
const text: string | undefined = '😀' as string | undefined;
try { if (text) { outer(text); } } catch { outer('a'); }
</script>
<template><button @click="() => { try { if (text) { outer(text); } } catch { outer('') } }">ñ</button></template>

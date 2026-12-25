<script lang="ts">
export function outer() { try { return 'ñ'; } catch (error) { return 1; } }
</script>
<script setup lang="ts">
try { outer(); } catch (error) { '😀'; }
try { outer(); } catch (used) { console.log(used); }
</script>
<template><button @click="() => { try { outer(); } catch (error) { outer(); } }">ñ</button></template>

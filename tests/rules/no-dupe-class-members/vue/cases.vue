<script lang="ts">
export class Outer { a() {} a() {} }
</script>
<script setup lang="ts">
class Inner { a = 1; static a = 2; a = 3; }
const inner = new Inner();
</script>
<template><button @click="() => { class T { b() {} b() {} } }">{{ inner }}</button></template>

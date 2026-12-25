<script lang="ts">
export class Outer { constructor() {} }
</script>
<script setup lang="ts">
class Inner extends Outer { constructor(...args: []) { super(...args); } }
const inner = new Inner();
</script>
<template><button @click="() => { class T { constructor() {} } }">{{ inner }}</button></template>

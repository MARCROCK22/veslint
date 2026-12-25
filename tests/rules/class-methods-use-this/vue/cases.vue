<script lang="ts">
export class Outer { method() {} uses() { return this; } }
</script>
<script setup lang="ts">
class Inner { method() {} arrow = () => {}; static s() {} }
const make = () => class { method() {} };
</script>
<template><button @click="() => { class T { method() {} } }">{{ make() }}</button></template>

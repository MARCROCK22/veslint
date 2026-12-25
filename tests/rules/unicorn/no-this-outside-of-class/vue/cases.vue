<script lang="ts">
this.aA;
function plainA() { return this; }
const objectA = { methods: { refresh() { this.list = []; } } };
class ClassA { method() { return () => this; } }
function typedA(this: Window) { return this; }
</script>
<script setup lang="ts">
this.aB;
function plainB() { return this; }
const objectB = { methods: { refresh() { this.list = []; } } };
class ClassB { method() { return () => this; } }
function typedB(this: Window) { return this; }
</script>
<template>
  <button @click="() => { this.c; class Inner { method() { return this; } } }">a</button>
</template>

<template>
  <div>
    <b @click="foo" />
    <b @click="foo()" />
    <b @click="foo($event)" />
    <b @click="foo($event); bar()" />
    <b @click="() => foo()" />
    <b @click="e => foo(e)" />
    <b @click="(a, b) => foo(a, b)" />
    <b @click="async () => await foo()" />
    <b @click="async e => foo(e)" />
    <b @click="async function () { foo() }" />
    <b @click="function () { foo() }" />
    <b @click="() => { foo(); bar() }" />
    <b @click="count++" />
  </div>
</template>
<script setup lang="ts">
function foo(e?: unknown, f?: unknown) {}
function bar() {}
</script>

<template>
  <ul :a="x + x" :b>
    <li v-for="(item, i) of items" :key="i" @click="pick(item, other)">{{ item.name }}<i v-text="i" /></li>
    <my-list v-slot="{ row }">{{ row }}{{ nope }}</my-list>
    <p a a="1">&amp;&nope;</p>
    <p v-if="a +"></p>
    <!-- note -->
  </ul>
</template>

<script lang="ts">
export default {}
</script>

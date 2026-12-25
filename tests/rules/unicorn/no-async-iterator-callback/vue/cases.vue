<template>
  <p @click="set.values().filter(async value => value)">{{ set.values().some(check) }}</p>
</template>

<script lang="ts">
const shared = new Set<number>();
shared.values().filter(async value => value);
export default { name: 'cases' };
</script>

<script setup lang="ts">
declare const set: Set<number>;
declare function check(value: number): Promise<boolean>;
const named = async (value: number) => value > 1;
set.values().filter(async value => value);
set.values().some(check);
  set.values().every(named);
set.values().every(value => value > 1);
</script>

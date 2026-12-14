<script lang="ts">
import type { User } from '../types';
export type { User };
</script>

<script setup lang="ts">
import { start } from '../app';
import Counter from './Counter.vue';
import Other from './Counter.vue';
import { missing } from '../types';
import * as types from '../types';
const props = defineProps<{ user: types.User }>();
start(props.user, types.Missing);
const load = () => import('./Counter.vue');
</script>

<template>
  <Counter :a="missing" @click="load" /><Other />
</template>

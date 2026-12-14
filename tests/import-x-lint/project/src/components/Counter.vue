<script lang="ts">
import { defineComponent } from 'vue';
import Panel from './Panel.svelte';
import { old, fresh } from '../old';
import * as api from '../api';
const late = require('../old');
export const named = 1;
export const unusedInVue = [old, fresh, api.missing, late, Panel];
export default defineComponent({});
import '../side';
</script>

<template>
  <div>{{ named }}</div>
</template>

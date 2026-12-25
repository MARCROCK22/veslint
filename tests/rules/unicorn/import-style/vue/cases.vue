<template>
  <p @click="import('util')">{{ require('util') }}</p>
</template>

<script lang="ts">
import util from 'util';
import { inspect } from 'util';
export default { load: () => import('util') };
</script>

<script setup lang="ts">
import * as path from 'path';
import path2 from 'node:path';
const util2 = await import('util');
const { join } = await import('path');
</script>

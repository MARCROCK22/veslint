<template>
  <div>
    <b v-for="injected in 5" :key="injected" />
    <b v-for="alias in 5" :key="alias" />
    <b v-for="free in 5" :key="free" />
  </div>
</template>
<script lang="ts">
export default {
  inject: { injected: 'x', alias: { from: 'y' } }
}
</script>

<template>
  <div>
    <b v-for="injected in 5" :key="injected" />
    <b v-for="other in 5" :key="other" />
  </div>
</template>
<script lang="ts">
export default {
  inject: ['injected']
}
</script>

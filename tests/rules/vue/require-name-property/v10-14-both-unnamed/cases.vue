<script lang="ts">
export default { inheritAttrs: false }
</script>
<script setup lang="ts">
defineOptions({ ['name']: 'x' })
export const b = defineComponent({ name: 'Inner' })
</script>

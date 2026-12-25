<script setup lang="ts">
const props = withDefaults(defineProps<{
  a?: boolean
  b?: boolean | string
  c?: string | boolean
  d?: string | boolean
  e?: string
}>(), {
  a: true,
  b: true,
  c: false,
  d: 'x',
  e: 'y',
})
</script>

<script setup lang="ts">
withDefaults(defineProps<{
  a?: boolean
  b?: boolean | string
  c?: string | number
  d?: 'x' | true
  e: string
}>(), {})
</script>

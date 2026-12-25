<script setup lang="ts">
const props = defineProps<{ a: string }>()
;`${{ v: [props] }}`;
</script>

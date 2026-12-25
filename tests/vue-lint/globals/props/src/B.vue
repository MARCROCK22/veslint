<script setup lang="ts">
interface Props { b: string }
const props = defineProps<Props>()
;`${{ v: [props] }}`;
const mine: Props = null!
;`${{ v: [mine] }}`;
;`${{ v: [shared] }}`;
;`${{ v: [mine.a] }}`;
</script>

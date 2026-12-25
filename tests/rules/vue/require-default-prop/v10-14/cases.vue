<script lang="ts">
export default {
  props: {
    a: Boolean,
    b: [Boolean],
    c: [Boolean, String],
    d: [String, Number],
    e: { type: [String, Boolean] },
    f: { type: [String, Number] },
    g: [, Boolean],
    h: [Boolean, String] as PropType<any>,
    i: { type: ['Boolean'] },
    j: [],
  }
}
</script>

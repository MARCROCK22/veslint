<script lang="ts">
export default {
  props: {
    a: { type: Boolean, default: true },
    b: { type: [Boolean], default: false },
    c: { type: [Boolean, String], default: true },
    d: { type: [String, Boolean], default: false },
    e: { type: [String, Boolean], default: 'x' },
    f: { type: [, Boolean], default: () => true },
    g: { type: [Boolean, String] as PropType<any>, default: true },
    h: { type: [Boolean, String], default: undefined },
    i: { type: [Boolean, String], default() { return true } },
    j: [Boolean, String],
    k: { type: Boolean, default: () => false },
  }
}
</script>

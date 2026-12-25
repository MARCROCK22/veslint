<script lang="ts">
const foo_bar = {}
export default {
  components: {
    ['fooBar']: a,
    [ 'foo-baz' ]: a,
    [`foo-qux`]: a,
    [foo_bar]: a,
    [`a${1}`]: a,
    ["with-method"]() {},
    foo_bar,
    'plain-key': a,
  }
}
</script>

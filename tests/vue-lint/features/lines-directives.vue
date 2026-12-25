<docs>  </docs>
<script lang="ts">
const a = 'http://example.com'; // eslint-disable-line unicorn/prefer-https
const b = 'http://example.com'; const c = 'http://example.com'; // eslint-disable-line unicorn/prefer-https
// eslint-disable-next-line unicorn/prefer-https
const d = 'http://example.com';
const e = 'http://example.com';
a + b + c + d + e; 
export {};
</script>

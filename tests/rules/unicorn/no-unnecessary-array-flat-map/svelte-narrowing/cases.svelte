<script lang="ts">
const values = ['a', 1];
const strings = values.flatMap(value => typeof value === 'string' && value.length < 4 ? [value] : []);
strings[0].toUpperCase();
</script>

<p>{strings.flatMap(value => value.length > 1 ? [value] : [])}</p>

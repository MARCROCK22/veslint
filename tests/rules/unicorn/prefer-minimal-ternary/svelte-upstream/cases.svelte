<script lang="ts">
  test ? call(a) : call(b);
  test ? {shared, value: 1} : {shared, value: 2};
</script>
<p>{test ? object.store[key](a) : object.store[key](b)}</p>
<p>{test ? call(c, first+second) : call(d, first + second)}</p>
<p>{test ? {shared, value: 1} : {shared, value: 2}}</p>
<p>{test ? {shared, value: 1} : {shared, value: 2}}</p>

<script>
	let { hidden } = $props();
</script>
<img src="a" alt="image of a cat" />
<img src="a" alt="A Photo" aria-hidden="true" />
<img src="a" alt="A Photo" aria-hidden />
<img src="a" alt="A Photo" aria-hidden="false" />
<img src="a" alt="A Photo" aria-hidden={hidden} />
<img src="a" alt="A Photo" aria-hidden={true} />
<img src="a"
	alt="picture" />
<img src="a" alt="photography" />
<img src="a" alt={'photo'} />
<img src="a" alt />

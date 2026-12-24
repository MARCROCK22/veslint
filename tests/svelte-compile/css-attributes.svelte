<script>
	let { t, o } = $props();
</script>
<input type="text" data-a="B" />
<input type={t} />
<a href="/x.pdf" title>x</a>
<b {...o}>x</b>
<details open><summary>x</summary></details>
<dialog>x</dialog>
<style>
	[type="text"] { color: red; }
	[type='TEXT'] { color: red; }
	[type="TEXT" i] { color: red; }
	[type="TEXT" s] { color: red; }
	[data-a="b"] { color: red; }
	[data-a=B] { color: red; }
	[href$=".pdf"] { color: red; }
	[href^="x"] { color: red; }
	[href*="x"] { color: red; }
	[title] { color: red; }
	[lang|="en"] { color: red; }
	[ data-a ~= "B" ] { color: red; }
	a[missing] { color: red; }
	b[missing] { color: red; }
	details[open] { color: red; }
	dialog[open] { color: red; }
	a[open] { color: red; }
	[xlink|href] { color: red; }
	[*|href] { color: red; }
</style>

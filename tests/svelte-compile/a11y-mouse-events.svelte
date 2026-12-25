<div onmouseover={f}></div>
<div onmouseover={f} onfocus={f}></div>
<div onmouseover={f} onfocusin={f}></div>
<div onmouseout={f}></div>
<div onmouseout={f} onblur={f}></div>
<div onmouseout={f} onfocusout={f}></div>
<div on:mouseover={f} on:focusin={f}></div>
<div on:mouseout={f} on:focusin={f}></div>
<div {...rest} onmouseover={f}></div>
<script>
	let { f, ...rest } = $props();
</script>

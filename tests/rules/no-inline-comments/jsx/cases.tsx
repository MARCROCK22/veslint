const a = <p /* in a tag */ b="c" // after an attribute
>{/* in a child */}{ /* with spaces */ }{/* before */ 1 /* after */} // text /* text */ {
	// a line
}
{/* alone */}
	{ /* alone with spaces */ }
{/* one */ /* two */}
{/* over
two lines */}
{ // a line in braces
}
{/* before a text */} text
text {/* after a text */}
<b>{/* in an element */}</b>
{
	/* in the middle */
}
{/* in a line */
}
{
/* in another line */}
<p a={/* in an attribute */ 1} b={
	/* alone in an attribute */
	2} />
</p>; // after
const b = {/* in an object */};
{/* in a block */}
/* eslint-something */ const c = 1; // eslint-something
const d = 1; /* global a */ const e = 2; // global a
const f = 1; /* exported a */ // eslint no-alert: 0
const g = 1; /* eslint no-alert: 0 */

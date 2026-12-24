declare namespace JSX { interface IntrinsicElements { [k: string]: any } interface Element {} }
const a = <div className="a long class name" id="x">text</div>
const b = (
  <div>
    some text of the element that is long
    {/* a comment in JSX that is long enough */}
    {/* one */ /* two */}
    {
      /* a comment that is long enough in braces */
    }
    {'a string that is long enough to be past'}
    {`a template that is long enough to be past`}
    <a href="https://example.com/a/long/url">x</a>
    <b title='a title that is long enough to be'
    /> {/* a comment after the element, long */}
  </div>
)

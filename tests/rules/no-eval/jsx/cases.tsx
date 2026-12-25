/* global window */
const element = <div title={eval('1')}>{window.eval('1')}</div>;
const handler = <button onClick={eval} />;
const lower = <eval />;
const member = <eval.Name />;
const other = <window.eval />;
export { element, handler, lower, member, other };

// The default export of a variable that changes is a live binding: `export default` is not.
let count = 1;
count++;
const other = 2;
export {
	count as default, // keep
	other,
};

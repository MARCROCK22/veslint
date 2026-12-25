// a comment

/* two
   lines */ export const a = 1; /* after

*/ // the last one
/* before */ export const b = `
  // not a comment

  ${/* inside */ a}
`;
export const c = 1; // after code
	
/** Documentation
 *  of d
 */
export function d(
  // the parameter
  x: number, /* and
  more */
  /* alone */
): number {
  /* a */ /* b */
  return x;
  /* a
  b */ /* c
  d */
}

// the end

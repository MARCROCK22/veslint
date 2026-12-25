// `jsx: "react-jsx"`: the automatic runtime imports its own factory, so no element references a
// `React` in its scopes.
import React from 'react';
export const a = <div />;
export const b = <></>;

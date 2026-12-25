declare namespace JSX {
  interface IntrinsicElements {
    [name: string]: any;
  }
}
declare const width: number;
declare const other: object;
declare function Box(props: object): any;
declare const motion: { div: (props: object) => any };

export const elements = [
  <div style={{ paddingLeft: 1, padding: 2 }} />,
  <div style={{ padding: 2, paddingLeft: 1 }} />,
  <div style={{ marginTop: 1, 'margin-left': 2, margin: '3px' }} />,
  <div style={{ borderTopColor: 'red', border: '1px solid' }} />,
  <div style={{ borderTopColor: 'red', borderTop: 'none', border: 'none' }} />,
  <div style={{ fontVariantCaps: 'normal', font: 'inherit' }} />,
  <div style={{ lineHeight: 2, font: 'inherit' }} />,
  <div style={{ backgroundPositionX: 1, backgroundPosition: '2px' }} />,
  <div style={{ textWrapMode: 'wrap', whiteSpace: 'nowrap' }} />,
  <div style={{ caretColor: 'red', caret: 'auto' }} />,
  <div style={{ rowGap: 1, gap: 2 }} />,
  <div style={{ gridRowGap: 1, gridGap: 2 }} />,
  <div style={{ top: 0, inset: 1 }} />,
  <div style={{ MozTransitionDelay: '1s', MozTransition: 'none' }} />,
  <div style={{ WebkitTransitionDelay: '1s', transition: 'none' }} />,
  <div style={{ transitionDelay: '1s', WebkitTransition: 'none' }} />,
  <div style={{ msTransitionDelay: '1s', '-ms-transition': 'none' }} />,
  <div style={({ paddingLeft: 1, padding: 2 } as object)!} />,
  <my-box style={{ paddingLeft: 1, padding: 2 }} />,

  // A repeated key keeps its first place
  <div style={{ padding: 1, paddingLeft: 2, padding: 3 } as object} />,

  // Values that are not static, or say `!important`
  <div style={{ paddingLeft: width, padding: 2 }} />,
  <div style={{ paddingLeft: 1, padding: width }} />,
  <div style={{ paddingLeft: '1px !important', padding: 2 }} />,
  <div style={{ paddingLeft: '1px ! IMPORTANT', padding: 2 }} />,
  <div style={{ paddingLeft: '1px !importantly', padding: 2 }} />,
  <div style={{ paddingLeft: ' ', padding: 2 }} />,
  <div style={{ paddingLeft: null, padding: 2 }} />,
  <div style={{ paddingLeft: true, padding: 2 }} />,
  <div style={{ paddingLeft: -1, padding: +2 }} />,
  <div style={{ paddingLeft: 1e999, padding: 2 }} />,
  <div style={{ paddingLeft: (1 as number), padding: `2px` }} />,
  <div style={{ paddingLeft: `${width}px`, padding: 2 }} />,

  // Objects that are not known whole
  <div style={{ paddingLeft: 1, ...other, padding: 2 }} />,
  <div style={{ paddingLeft: 1, ['padding']: 2 }} />,
  <div style={{ paddingLeft: 1, padding() {} }} />,
  <div style={{ paddingLeft: 1, get padding() { return 1; } }} />,
  <div style={{ paddingLeft: 1, 0: 2, padding: 3 }} />,

  // Not the style of an element
  <Box style={{ paddingLeft: 1, padding: 2 }} />,
  <motion.div style={{ paddingLeft: 1, padding: 2 }} />,
  <div css={{ paddingLeft: 1, padding: 2 }} />,
  <div style="padding-left: 1px; padding: 2px" />,
  <div style={[{ paddingLeft: 1, padding: 2 }]} />,
  <svg:rect style={{ paddingLeft: 1, padding: 2 }} />,
];

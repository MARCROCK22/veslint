module rules

import estree
import math
import time

// Port of the `unicorn/no-invalid-style-set-property` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions. Like unicorn's, it reads types when the parser has a program.

const unissp_messages = {
	'no-invalid-style-set-property/property':       'Use the CSS property name `{{replacement}}` instead of `{{property}}` in `setProperty()`.'
	'no-invalid-style-set-property/value':          'Pass `important` as the priority argument instead of including `!important` in the value.'
	'no-invalid-style-set-property/priority':       'The `setProperty()` priority must be an empty string or `important` (case-insensitive).'
	'no-invalid-style-set-property/replace':        'Replace with `{{replacement}}`.'
	'no-invalid-style-set-property/move-important': 'Move `!important` to the priority argument.'
}

// unissp_css_properties are the properties css-tree knows (the keys of `lexer.properties` of
// @eslint/css-tree 4.1.5).
const unissp_css_properties = [
	'--*',
	'-ms-accelerator',
	'-ms-block-progression',
	'-ms-content-zoom-chaining',
	'-ms-content-zoom-limit',
	'-ms-content-zoom-limit-max',
	'-ms-content-zoom-limit-min',
	'-ms-content-zoom-snap',
	'-ms-content-zoom-snap-points',
	'-ms-content-zoom-snap-type',
	'-ms-content-zooming',
	'-ms-filter',
	'-ms-flow-from',
	'-ms-flow-into',
	'-ms-grid-columns',
	'-ms-grid-rows',
	'-ms-high-contrast-adjust',
	'-ms-hyphenate-limit-chars',
	'-ms-hyphenate-limit-lines',
	'-ms-hyphenate-limit-zone',
	'-ms-ime-align',
	'-ms-overflow-style',
	'-ms-scroll-chaining',
	'-ms-scroll-limit',
	'-ms-scroll-limit-x-max',
	'-ms-scroll-limit-x-min',
	'-ms-scroll-limit-y-max',
	'-ms-scroll-limit-y-min',
	'-ms-scroll-rails',
	'-ms-scroll-snap-points-x',
	'-ms-scroll-snap-points-y',
	'-ms-scroll-snap-type',
	'-ms-scroll-snap-x',
	'-ms-scroll-snap-y',
	'-ms-scroll-translation',
	'-ms-scrollbar-3dlight-color',
	'-ms-scrollbar-arrow-color',
	'-ms-scrollbar-base-color',
	'-ms-scrollbar-darkshadow-color',
	'-ms-scrollbar-face-color',
	'-ms-scrollbar-highlight-color',
	'-ms-scrollbar-shadow-color',
	'-ms-scrollbar-track-color',
	'-ms-text-autospace',
	'-ms-touch-select',
	'-ms-user-select',
	'-ms-wrap-flow',
	'-ms-wrap-margin',
	'-ms-wrap-through',
	'-moz-appearance',
	'-moz-binding',
	'-moz-border-bottom-colors',
	'-moz-border-left-colors',
	'-moz-border-right-colors',
	'-moz-border-top-colors',
	'-moz-context-properties',
	'-moz-float-edge',
	'-moz-force-broken-image-icon',
	'-moz-orient',
	'-moz-outline-radius',
	'-moz-outline-radius-bottomleft',
	'-moz-outline-radius-bottomright',
	'-moz-outline-radius-topleft',
	'-moz-outline-radius-topright',
	'-moz-stack-sizing',
	'-moz-text-blink',
	'-moz-user-focus',
	'-moz-user-input',
	'-moz-user-modify',
	'-moz-window-dragging',
	'-moz-window-shadow',
	'-webkit-appearance',
	'-webkit-border-after',
	'-webkit-border-after-color',
	'-webkit-border-after-style',
	'-webkit-border-after-width',
	'-webkit-border-before',
	'-webkit-border-before-color',
	'-webkit-border-before-style',
	'-webkit-border-before-width',
	'-webkit-border-end',
	'-webkit-border-end-color',
	'-webkit-border-end-style',
	'-webkit-border-end-width',
	'-webkit-border-start',
	'-webkit-border-start-color',
	'-webkit-border-start-style',
	'-webkit-border-start-width',
	'-webkit-box-reflect',
	'-webkit-line-clamp',
	'-webkit-mask',
	'-webkit-mask-attachment',
	'-webkit-mask-clip',
	'-webkit-mask-composite',
	'-webkit-mask-image',
	'-webkit-mask-origin',
	'-webkit-mask-position',
	'-webkit-mask-position-x',
	'-webkit-mask-position-y',
	'-webkit-mask-repeat',
	'-webkit-mask-repeat-x',
	'-webkit-mask-repeat-y',
	'-webkit-mask-size',
	'-webkit-overflow-scrolling',
	'-webkit-tap-highlight-color',
	'-webkit-text-fill-color',
	'-webkit-text-stroke',
	'-webkit-text-stroke-color',
	'-webkit-text-stroke-width',
	'-webkit-touch-callout',
	'-webkit-user-modify',
	'-webkit-user-select',
	'accent-color',
	'align-content',
	'align-items',
	'align-self',
	'align-tracks',
	'alignment-baseline',
	'all',
	'anchor-name',
	'anchor-scope',
	'animation',
	'animation-composition',
	'animation-delay',
	'animation-direction',
	'animation-duration',
	'animation-fill-mode',
	'animation-iteration-count',
	'animation-name',
	'animation-play-state',
	'animation-range',
	'animation-range-end',
	'animation-range-start',
	'animation-timeline',
	'animation-timing-function',
	'animation-trigger',
	'appearance',
	'aspect-ratio',
	'backdrop-filter',
	'backface-visibility',
	'background',
	'background-attachment',
	'background-blend-mode',
	'background-clip',
	'background-color',
	'background-image',
	'background-origin',
	'background-position',
	'background-position-x',
	'background-position-y',
	'background-repeat',
	'background-size',
	'baseline-shift',
	'baseline-source',
	'block-size',
	'border',
	'border-block',
	'border-block-color',
	'border-block-end',
	'border-block-end-color',
	'border-block-end-style',
	'border-block-end-width',
	'border-block-start',
	'border-block-start-color',
	'border-block-start-style',
	'border-block-start-width',
	'border-block-style',
	'border-block-width',
	'border-bottom',
	'border-bottom-color',
	'border-bottom-left-radius',
	'border-bottom-right-radius',
	'border-bottom-style',
	'border-bottom-width',
	'border-collapse',
	'border-color',
	'border-end-end-radius',
	'border-end-start-radius',
	'border-image',
	'border-image-outset',
	'border-image-repeat',
	'border-image-slice',
	'border-image-source',
	'border-image-width',
	'border-inline',
	'border-inline-color',
	'border-inline-end',
	'border-inline-end-color',
	'border-inline-end-style',
	'border-inline-end-width',
	'border-inline-start',
	'border-inline-start-color',
	'border-inline-start-style',
	'border-inline-start-width',
	'border-inline-style',
	'border-inline-width',
	'border-left',
	'border-left-color',
	'border-left-style',
	'border-left-width',
	'border-radius',
	'border-right',
	'border-right-color',
	'border-right-style',
	'border-right-width',
	'border-shape',
	'border-spacing',
	'border-start-end-radius',
	'border-start-start-radius',
	'border-style',
	'border-top',
	'border-top-color',
	'border-top-left-radius',
	'border-top-right-radius',
	'border-top-style',
	'border-top-width',
	'border-width',
	'bottom',
	'box-align',
	'box-decoration-break',
	'box-direction',
	'box-flex',
	'box-flex-group',
	'box-lines',
	'box-ordinal-group',
	'box-orient',
	'box-pack',
	'box-shadow',
	'box-sizing',
	'break-after',
	'break-before',
	'break-inside',
	'caption-side',
	'caret',
	'caret-animation',
	'caret-color',
	'caret-shape',
	'clear',
	'clip',
	'clip-path',
	'clip-rule',
	'color',
	'color-interpolation',
	'color-interpolation-filters',
	'color-scheme',
	'column-count',
	'column-fill',
	'column-gap',
	'column-height',
	'column-rule',
	'column-rule-color',
	'column-rule-style',
	'column-rule-width',
	'column-span',
	'column-width',
	'column-wrap',
	'columns',
	'contain',
	'contain-intrinsic-block-size',
	'contain-intrinsic-height',
	'contain-intrinsic-inline-size',
	'contain-intrinsic-size',
	'contain-intrinsic-width',
	'container',
	'container-name',
	'container-type',
	'content',
	'content-visibility',
	'corner-block-end-shape',
	'corner-block-start-shape',
	'corner-bottom-shape',
	'corner-bottom-left-shape',
	'corner-bottom-right-shape',
	'corner-end-end-shape',
	'corner-end-start-shape',
	'corner-inline-end-shape',
	'corner-inline-start-shape',
	'corner-left-shape',
	'corner-right-shape',
	'corner-shape',
	'corner-start-start-shape',
	'corner-start-end-shape',
	'corner-top-shape',
	'corner-top-left-shape',
	'corner-top-right-shape',
	'counter-increment',
	'counter-reset',
	'counter-set',
	'cursor',
	'cx',
	'cy',
	'd',
	'direction',
	'display',
	'dominant-baseline',
	'dynamic-range-limit',
	'empty-cells',
	'field-sizing',
	'fill',
	'fill-opacity',
	'fill-rule',
	'filter',
	'flex',
	'flex-basis',
	'flex-direction',
	'flex-flow',
	'flex-grow',
	'flex-line-count',
	'flex-shrink',
	'flex-wrap',
	'float',
	'flood-color',
	'flood-opacity',
	'font',
	'font-family',
	'font-feature-settings',
	'font-kerning',
	'font-language-override',
	'font-optical-sizing',
	'font-palette',
	'font-size',
	'font-size-adjust',
	'font-smooth',
	'font-stretch',
	'font-style',
	'font-synthesis',
	'font-synthesis-position',
	'font-synthesis-small-caps',
	'font-synthesis-style',
	'font-synthesis-weight',
	'font-variant',
	'font-variant-alternates',
	'font-variant-caps',
	'font-variant-east-asian',
	'font-variant-emoji',
	'font-variant-ligatures',
	'font-variant-numeric',
	'font-variant-position',
	'font-variation-settings',
	'font-weight',
	'font-width',
	'forced-color-adjust',
	'frame-sizing',
	'gap',
	'grid',
	'grid-area',
	'grid-auto-columns',
	'grid-auto-flow',
	'grid-auto-rows',
	'grid-column',
	'grid-column-end',
	'grid-column-gap',
	'grid-column-start',
	'grid-gap',
	'grid-row',
	'grid-row-end',
	'grid-row-gap',
	'grid-row-start',
	'grid-template',
	'grid-template-areas',
	'grid-template-columns',
	'grid-template-rows',
	'hanging-punctuation',
	'height',
	'hyphenate-character',
	'hyphenate-limit-chars',
	'hyphens',
	'image-orientation',
	'image-rendering',
	'image-resolution',
	'ime-mode',
	'initial-letter',
	'initial-letter-align',
	'inline-size',
	'inset',
	'inset-block',
	'inset-block-end',
	'inset-block-start',
	'inset-inline',
	'inset-inline-end',
	'inset-inline-start',
	'interpolate-size',
	'isolation',
	'interactivity',
	'interest-delay',
	'interest-delay-end',
	'interest-delay-start',
	'justify-content',
	'justify-items',
	'justify-self',
	'justify-tracks',
	'left',
	'letter-spacing',
	'lighting-color',
	'line-break',
	'line-clamp',
	'line-height',
	'line-height-step',
	'link-parameters',
	'list-style',
	'list-style-image',
	'list-style-position',
	'list-style-type',
	'margin',
	'margin-block',
	'margin-block-end',
	'margin-block-start',
	'margin-bottom',
	'margin-inline',
	'margin-inline-end',
	'margin-inline-start',
	'margin-left',
	'margin-right',
	'margin-top',
	'margin-trim',
	'marker',
	'marker-end',
	'marker-mid',
	'marker-start',
	'mask',
	'mask-border',
	'mask-border-mode',
	'mask-border-outset',
	'mask-border-repeat',
	'mask-border-slice',
	'mask-border-source',
	'mask-border-width',
	'mask-clip',
	'mask-composite',
	'mask-image',
	'mask-mode',
	'mask-origin',
	'mask-position',
	'mask-repeat',
	'mask-size',
	'mask-type',
	'masonry-auto-flow',
	'math-depth',
	'math-shift',
	'math-style',
	'max-block-size',
	'max-height',
	'max-inline-size',
	'max-lines',
	'max-width',
	'min-block-size',
	'min-height',
	'min-inline-size',
	'min-width',
	'mix-blend-mode',
	'object-fit',
	'object-position',
	'object-view-box',
	'offset',
	'offset-anchor',
	'offset-distance',
	'offset-path',
	'offset-position',
	'offset-rotate',
	'opacity',
	'order',
	'orphans',
	'outline',
	'outline-color',
	'outline-offset',
	'outline-style',
	'outline-width',
	'overflow',
	'overflow-anchor',
	'overflow-block',
	'overflow-clip-box',
	'overflow-clip-margin',
	'overflow-inline',
	'overflow-wrap',
	'overflow-x',
	'overflow-y',
	'overlay',
	'overscroll-behavior',
	'overscroll-behavior-block',
	'overscroll-behavior-inline',
	'overscroll-behavior-x',
	'overscroll-behavior-y',
	'padding',
	'padding-block',
	'padding-block-end',
	'padding-block-start',
	'padding-bottom',
	'padding-inline',
	'padding-inline-end',
	'padding-inline-start',
	'padding-left',
	'padding-right',
	'padding-top',
	'page',
	'page-break-after',
	'page-break-before',
	'page-break-inside',
	'paint-order',
	'path-length',
	'perspective',
	'perspective-origin',
	'place-content',
	'place-items',
	'place-self',
	'pointer-events',
	'position',
	'position-anchor',
	'position-area',
	'position-try',
	'position-try-fallbacks',
	'position-try-order',
	'position-visibility',
	'print-color-adjust',
	'quotes',
	'r',
	'reading-flow',
	'reading-order',
	'resize',
	'right',
	'rotate',
	'row-gap',
	'ruby-align',
	'ruby-merge',
	'ruby-overhang',
	'ruby-position',
	'rx',
	'ry',
	'scale',
	'scroll-axis-lock',
	'scroll-behavior',
	'scroll-initial-target',
	'scroll-margin',
	'scroll-margin-block',
	'scroll-margin-block-end',
	'scroll-margin-block-start',
	'scroll-margin-bottom',
	'scroll-margin-inline',
	'scroll-margin-inline-end',
	'scroll-margin-inline-start',
	'scroll-margin-left',
	'scroll-margin-right',
	'scroll-margin-top',
	'scroll-marker-group',
	'scroll-padding',
	'scroll-padding-block',
	'scroll-padding-block-end',
	'scroll-padding-block-start',
	'scroll-padding-bottom',
	'scroll-padding-inline',
	'scroll-padding-inline-end',
	'scroll-padding-inline-start',
	'scroll-padding-left',
	'scroll-padding-right',
	'scroll-padding-top',
	'scroll-snap-align',
	'scroll-snap-coordinate',
	'scroll-snap-destination',
	'scroll-snap-points-x',
	'scroll-snap-points-y',
	'scroll-snap-stop',
	'scroll-snap-type',
	'scroll-snap-type-x',
	'scroll-snap-type-y',
	'scroll-target-group',
	'scroll-timeline',
	'scroll-timeline-axis',
	'scroll-timeline-name',
	'scrollbar-color',
	'scrollbar-gutter',
	'scrollbar-width',
	'shape-image-threshold',
	'shape-margin',
	'shape-outside',
	'shape-rendering',
	'speak-as',
	'stop-color',
	'stop-opacity',
	'stroke',
	'stroke-color',
	'stroke-dasharray',
	'stroke-dashoffset',
	'stroke-linecap',
	'stroke-linejoin',
	'stroke-miterlimit',
	'stroke-opacity',
	'stroke-width',
	'tab-size',
	'table-layout',
	'text-align',
	'text-align-last',
	'text-anchor',
	'text-autospace',
	'text-box',
	'text-box-edge',
	'text-box-trim',
	'text-combine-upright',
	'text-decoration',
	'text-decoration-color',
	'text-decoration-inset',
	'text-decoration-line',
	'text-decoration-skip',
	'text-decoration-skip-ink',
	'text-decoration-style',
	'text-decoration-thickness',
	'text-emphasis',
	'text-emphasis-color',
	'text-emphasis-position',
	'text-emphasis-style',
	'text-fit',
	'text-indent',
	'text-justify',
	'text-orientation',
	'text-overflow',
	'text-rendering',
	'text-shadow',
	'text-size-adjust',
	'text-spacing-trim',
	'text-transform',
	'text-underline-offset',
	'text-underline-position',
	'text-wrap',
	'text-wrap-mode',
	'text-wrap-style',
	'timeline-scope',
	'timeline-trigger',
	'timeline-trigger-activation-range',
	'timeline-trigger-activation-range-end',
	'timeline-trigger-activation-range-start',
	'timeline-trigger-active-range',
	'timeline-trigger-active-range-end',
	'timeline-trigger-active-range-start',
	'timeline-trigger-name',
	'timeline-trigger-source',
	'top',
	'touch-action',
	'transform',
	'transform-box',
	'transform-origin',
	'transform-style',
	'transition',
	'transition-behavior',
	'transition-delay',
	'transition-duration',
	'transition-property',
	'transition-timing-function',
	'translate',
	'trigger-scope',
	'unicode-bidi',
	'user-select',
	'vector-effect',
	'vertical-align',
	'view-timeline',
	'view-timeline-axis',
	'view-timeline-inset',
	'view-timeline-name',
	'view-transition-class',
	'view-transition-name',
	'view-transition-scope',
	'visibility',
	'white-space',
	'white-space-collapse',
	'widows',
	'width',
	'will-change',
	'window-drag',
	'word-break',
	'word-spacing',
	'word-wrap',
	'writing-mode',
	'x',
	'y',
	'z-index',
	'zoom',
	'-moz-background-clip',
	'-moz-border-radius-bottomleft',
	'-moz-border-radius-bottomright',
	'-moz-border-radius-topleft',
	'-moz-border-radius-topright',
	'-moz-control-character-visibility',
	'-moz-osx-font-smoothing',
	'-moz-user-select',
	'-ms-flex-align',
	'-ms-flex-item-align',
	'-ms-flex-line-pack',
	'-ms-flex-negative',
	'-ms-flex-pack',
	'-ms-flex-order',
	'-ms-flex-positive',
	'-ms-flex-preferred-size',
	'-ms-interpolation-mode',
	'-ms-grid-column-align',
	'-ms-grid-row-align',
	'-ms-hyphenate-limit-last',
	'-webkit-background-clip',
	'-webkit-column-break-after',
	'-webkit-column-break-before',
	'-webkit-column-break-inside',
	'-webkit-font-smoothing',
	'-webkit-mask-box-image',
	'-webkit-print-color-adjust',
	'-webkit-text-security',
	'-webkit-user-drag',
	'behavior',
	'cue',
	'cue-after',
	'cue-before',
	'glyph-orientation-horizontal',
	'glyph-orientation-vertical',
	'kerning',
	'pause',
	'pause-after',
	'pause-before',
	'position-try-options',
	'rest',
	'rest-after',
	'rest-before',
	'speak',
	'voice-balance',
	'voice-duration',
	'voice-family',
	'voice-pitch',
	'voice-range',
	'voice-rate',
	'voice-stress',
	'voice-volume',
	'white-space-trim',
]

// unissp_webkit_properties are additionalWebkitProperties: standard ones css-tree lacks.
const unissp_webkit_properties = [
	'-webkit-align-content',
	'-webkit-align-items',
	'-webkit-align-self',
	'-webkit-animation',
	'-webkit-animation-delay',
	'-webkit-animation-direction',
	'-webkit-animation-duration',
	'-webkit-animation-fill-mode',
	'-webkit-animation-iteration-count',
	'-webkit-animation-name',
	'-webkit-animation-play-state',
	'-webkit-animation-timing-function',
	'-webkit-backface-visibility',
	'-webkit-background-origin',
	'-webkit-background-size',
	'-webkit-border-bottom-left-radius',
	'-webkit-border-bottom-right-radius',
	'-webkit-border-radius',
	'-webkit-border-top-left-radius',
	'-webkit-border-top-right-radius',
	'-webkit-box-align',
	'-webkit-box-flex',
	'-webkit-box-ordinal-group',
	'-webkit-box-orient',
	'-webkit-box-pack',
	'-webkit-box-shadow',
	'-webkit-box-sizing',
	'-webkit-filter',
	'-webkit-flex',
	'-webkit-flex-basis',
	'-webkit-flex-direction',
	'-webkit-flex-flow',
	'-webkit-flex-grow',
	'-webkit-flex-shrink',
	'-webkit-flex-wrap',
	'-webkit-justify-content',
	'-webkit-mask-box-image-outset',
	'-webkit-mask-box-image-repeat',
	'-webkit-mask-box-image-slice',
	'-webkit-mask-box-image-source',
	'-webkit-mask-box-image-width',
	'-webkit-order',
	'-webkit-perspective',
	'-webkit-perspective-origin',
	'-webkit-text-size-adjust',
	'-webkit-transform',
	'-webkit-transform-origin',
	'-webkit-transform-style',
	'-webkit-transition',
	'-webkit-transition-delay',
	'-webkit-transition-duration',
	'-webkit-transition-property',
	'-webkit-transition-timing-function',
]

// UnisspImportance is what getImportanceMarkers says of a value: the ends of its `!important` (where
// each starts, and where the value before it ends) and of its last token and comment.
struct UnisspImportance {
	markers          []UnisspMarker
	last_token_end   int
	last_comment_end int
}

struct UnisspMarker {
	start     int
	value_end int
	end       int
}

fn (mut c Checker) lint_unicorn_no_invalid_style_set_property(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !un_is_method_call(t, node, methods: ['setProperty'], minimum_arguments: 2) {
			continue
		}
		arguments := t.list(node, .arguments) or { continue }
		callee := t.node(node, .callee) or { continue }
		if arguments[..math.min(arguments.len, 3)].any(t.typ(it) == .spread_element)
			|| !c.unissp_is_style(mut ctx, t.node(callee, .object) or { continue }) {
			continue
		}
		property := c.un_static_value_for_control_flow(mut ctx, arguments[0]) or { StaticValue{} }
		value := c.un_static_value_for_control_flow(mut ctx, arguments[1]) or { StaticValue{} }
		priority := if arguments.len > 2 {
			c.un_static_value_for_control_flow(mut ctx, arguments[2]) or { StaticValue{} }
		} else {
			StaticValue{}
		}
		if property.found && property.value.kind == .string_ {
			name := stv_units_string(property.value.units)
			if replacement := unissp_css_property_name(name) {
				findings << Finding{
					stmt:        c.es_tree_position(t, arguments[0])
					message_id:  'no-invalid-style-set-property/property'
					data:        {
						'property':    name
						'replacement': replacement
					}
					suggestions: unissp_replacement(t, arguments[0], replacement)
				}
			}
		}
		if value.found && value.value.kind == .string_ {
			importance := unissp_importance(stv_units_string(value.value.units))
			if importance.markers.len > 0 {
				findings << Finding{
					stmt:        c.es_tree_position(t, arguments[1])
					message_id:  'no-invalid-style-set-property/value'
					suggestions: c.unissp_move_important(ctx, node, arguments, priority, importance)
				}
			}
		}
		if !value.found || !unissp_is_primitive(value.value) || value.value.kind == .null_
			|| (value.value.kind == .string_ && value.value.units.len == 0) || !priority.found
			|| !unissp_is_primitive(priority.value) || unissp_is_valid_priority(priority.value) {
			continue
		}
		mut can_suggest := false
		if text := unissp_direct_string(t, arguments[2]) {
			trimmed := js_trim(text)
			keyword := if trimmed.starts_with('!') { js_trim(trimmed[1..]) } else { trimmed }
			can_suggest = keyword.to_lower_ascii() == 'important'
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, arguments[2])
			message_id:  'no-invalid-style-set-property/priority'
			suggestions: if can_suggest {
				unissp_replacement(t, arguments[2], 'important')
			} else {
				[]Suggestion{}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// ---- the receiver

fn unissp_is_non_target(mut c Checker, t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	return t.typ(node) in [.object_expression, .array_expression] || un_is_undefined(t, node)
}

fn unissp_static_type(value JsAny, t &estree.EsTree, node int) UnbKind {
	return .non_target
}

// unissp_is_style ports isStyleReceiver.
fn (mut c Checker) unissp_is_style(mut ctx UnCtx, from int) bool {
	t := ctx.t
	options := UnbTypeOptions{
		target_type_names:               ['CSSStyleDeclaration', 'CSSStyleProperties']
		allow_nullish_in_mixed_union:    true
		treat_mixed_union_as_non_target: true
		static_type_hook:                unissp_static_type
		non_target_node_hook:            unissp_is_non_target
	}
	kind := c.unb_kind_of(t, from, options, mut ctx.types)
	if kind == .non_target {
		return false
	}
	node := un_unwrap_ts_expression(t, from)
	return kind == .target || (t.typ(node) == .chain_expression
		&& c.unissp_is_style(mut ctx, t.node(node, .expression) or { return false }))
		|| (t.typ(node) == .identifier && (t.string_of(node, .name) or { '' }) == 'style')
		|| un_is_member(t, node, properties: ['style'])
}

// ---- the arguments

// unissp_css_property_name ports getCssPropertyName: the name in CSS of a property written as in the
// style object, when it is one.
fn unissp_css_property_name(property string) ?string {
	if property == '' || property[0].is_digit() || !property.bytes().all(it.is_alnum())
		|| property.to_lower_ascii() in unissp_css_properties {
		return none
	}
	mut replacement := if property == 'cssFloat' { 'float' } else { unweb_hyphenated(property) }
	if replacement.starts_with('webkit-') {
		replacement = '-' + replacement
	}
	return if replacement in unissp_css_properties || replacement in unissp_webkit_properties {
		replacement
	} else {
		none
	}
}

// unissp_importance ports getImportanceMarkers: the `!important` of a value that are in no function or
// block.
fn unissp_importance(value string) UnisspImportance {
	mut markers := []UnisspMarker{}
	mut depth := 0
	mut bang := -1
	mut value_end := 0
	mut last_token_end := 0
	mut last_comment_end := 0
	for token in unweb_css_tokens(value) {
		text := value[token.start..token.end]
		match token.typ {
			.comment {
				last_comment_end = token.end
				continue
			}
			.white_space {
				continue
			}
			.function, .left_paren, .left_square, .left_curly {
				depth++
			}
			.right_paren, .right_square, .right_curly {
				depth = math.max(0, depth - 1)
			}
			.ident {
				if depth == 0 && bang >= 0
					&& unweb_js_lower(unweb_css_decode_identifier(text)) == 'important' {
					markers << UnisspMarker{
						start:     bang
						value_end: value_end
						end:       token.end
					}
				}
			}
			else {}
		}

		bang = -1
		if depth == 0 && token.typ == .delim && text == '!' {
			bang = token.start
			value_end = math.max(last_token_end, last_comment_end)
		}
		last_token_end = token.end
	}
	return UnisspImportance{
		markers:          markers
		last_token_end:   last_token_end
		last_comment_end: last_comment_end
	}
}

fn unissp_is_primitive(value JsAny) bool {
	return value.kind == .null_ || stv_typeof(value) !in ['object', 'function', 'symbol']
}

fn unissp_is_valid_priority(value JsAny) bool {
	return value.kind in [.null_, .undefined_, .hole_] || (value.kind == .string_
		&& stv_units_string(value.units).to_lower_ascii() in ['', 'important'])
}

// unissp_direct_string is the string written in the argument.
fn unissp_direct_string(t &estree.EsTree, node int) ?string {
	return un_static_string_value(t, un_unwrap_ts_expression(t, node))
}

// ---- the suggestions

fn unissp_quoted(t &estree.EsTree, from int, text string) Fix {
	node := un_unwrap_ts_expression(t, from)
	return fix_replace_range(t.nodes[node].start, t.nodes[node].end, unb_escape_string(text, "'"))
}

// unissp_replacement ports getReplacementSuggestion, for an argument that is written as a string.
fn unissp_replacement(t &estree.EsTree, node int, replacement string) []Suggestion {
	unissp_direct_string(t, node) or { return [] }
	return [
		Suggestion{
			message_id: 'no-invalid-style-set-property/replace'
			data:       {
				'replacement': replacement
			}
			fix:        unissp_quoted(t, node, replacement)
		},
	]
}

// unissp_move_important ports getValueSuggestion.
fn (mut c Checker) unissp_move_important(ctx &UnCtx, call int, arguments []int, priority StaticValue, importance UnisspImportance) []Suggestion {
	t := ctx.t
	value := unissp_direct_string(t, arguments[1]) or { return [] }
	marker := importance.markers[0]
	if importance.markers.len != 1 || marker.end != importance.last_token_end
		|| importance.last_comment_end > marker.start || marker.value_end == 0 {
		return []
	}
	mut fixes := [unissp_quoted(t, arguments[1], value[..marker.value_end])]
	if arguments.len > 2 {
		node := un_unwrap_ts_expression(t, arguments[2])
		if !priority.found || !unissp_is_valid_priority(priority.value)
			|| !(t.typ(node) in [.literal, .template_literal] || un_is_undefined(t, node)) {
			return []
		}
		if t.typ(node) == .template_literal {
			un_static_string_value(t, node) or { return [] }
		}
		fixes << unissp_quoted(t, arguments[2], 'important')
	} else {
		fixes << c.un_append_argument(t, ctx.tokens, call, "'important'") or { return [] }
	}
	_, fix := c.merge_fixes(fixes) or { return [] }
	return [
		Suggestion{
			message_id: 'no-invalid-style-set-property/move-important'
			fix:        fix
		},
	]
}

module rules

import time

// Port of the `react/no-unknown-property` rule of eslint-plugin-react 7.37.5: the attributes of the
// elements of the DOM have the names React knows.

const rnuk_messages = {
	'invalidPropOnTag':            "Invalid property '{{name}}' found on tag '{{tagName}}', but it is only allowed on: {{allowedTags}}"
	'unknownPropWithStandardName': "Unknown property '{{name}}' found, use '{{standardName}}' instead"
	'unknownProp':                 "Unknown property '{{name}}' found"
	'dataLowercaseRequired':       "React does not recognize data-* props with uppercase characters on a DOM element. Found '{{name}}', use '{{lowerCaseName}}' instead"
}

// The standard names of attributes that are written in another way.
const rnuk_names = {
	'accent-height':                'accentHeight'
	'alignment-baseline':           'alignmentBaseline'
	'arabic-form':                  'arabicForm'
	'baseline-shift':               'baselineShift'
	'cap-height':                   'capHeight'
	'clip-path':                    'clipPath'
	'clip-rule':                    'clipRule'
	'color-interpolation':          'colorInterpolation'
	'color-interpolation-filters':  'colorInterpolationFilters'
	'color-profile':                'colorProfile'
	'color-rendering':              'colorRendering'
	'dominant-baseline':            'dominantBaseline'
	'enable-background':            'enableBackground'
	'fill-opacity':                 'fillOpacity'
	'fill-rule':                    'fillRule'
	'flood-color':                  'floodColor'
	'flood-opacity':                'floodOpacity'
	'font-family':                  'fontFamily'
	'font-size':                    'fontSize'
	'font-size-adjust':             'fontSizeAdjust'
	'font-stretch':                 'fontStretch'
	'font-style':                   'fontStyle'
	'font-variant':                 'fontVariant'
	'font-weight':                  'fontWeight'
	'glyph-name':                   'glyphName'
	'glyph-orientation-horizontal': 'glyphOrientationHorizontal'
	'glyph-orientation-vertical':   'glyphOrientationVertical'
	'horiz-adv-x':                  'horizAdvX'
	'horiz-origin-x':               'horizOriginX'
	'image-rendering':              'imageRendering'
	'letter-spacing':               'letterSpacing'
	'lighting-color':               'lightingColor'
	'marker-end':                   'markerEnd'
	'marker-mid':                   'markerMid'
	'marker-start':                 'markerStart'
	'overline-position':            'overlinePosition'
	'overline-thickness':           'overlineThickness'
	'paint-order':                  'paintOrder'
	'panose-1':                     'panose1'
	'pointer-events':               'pointerEvents'
	'rendering-intent':             'renderingIntent'
	'shape-rendering':              'shapeRendering'
	'stop-color':                   'stopColor'
	'stop-opacity':                 'stopOpacity'
	'strikethrough-position':       'strikethroughPosition'
	'strikethrough-thickness':      'strikethroughThickness'
	'stroke-dasharray':             'strokeDasharray'
	'stroke-dashoffset':            'strokeDashoffset'
	'stroke-linecap':               'strokeLinecap'
	'stroke-linejoin':              'strokeLinejoin'
	'stroke-miterlimit':            'strokeMiterlimit'
	'stroke-opacity':               'strokeOpacity'
	'stroke-width':                 'strokeWidth'
	'text-anchor':                  'textAnchor'
	'text-decoration':              'textDecoration'
	'text-rendering':               'textRendering'
	'underline-position':           'underlinePosition'
	'underline-thickness':          'underlineThickness'
	'unicode-bidi':                 'unicodeBidi'
	'unicode-range':                'unicodeRange'
	'units-per-em':                 'unitsPerEm'
	'v-alphabetic':                 'vAlphabetic'
	'v-hanging':                    'vHanging'
	'v-ideographic':                'vIdeographic'
	'v-mathematical':               'vMathematical'
	'vector-effect':                'vectorEffect'
	'vert-adv-y':                   'vertAdvY'
	'vert-origin-x':                'vertOriginX'
	'vert-origin-y':                'vertOriginY'
	'word-spacing':                 'wordSpacing'
	'writing-mode':                 'writingMode'
	'x-height':                     'xHeight'
	'xlink:actuate':                'xlinkActuate'
	'xlink:arcrole':                'xlinkArcrole'
	'xlink:href':                   'xlinkHref'
	'xlink:role':                   'xlinkRole'
	'xlink:show':                   'xlinkShow'
	'xlink:title':                  'xlinkTitle'
	'xlink:type':                   'xlinkType'
	'xml:base':                     'xmlBase'
	'xml:lang':                     'xmlLang'
	'xml:space':                    'xmlSpace'
	'accept-charset':               'acceptCharset'
	'class':                        'className'
	'http-equiv':                   'httpEquiv'
	'crossorigin':                  'crossOrigin'
	'for':                          'htmlFor'
	'nomodule':                     'noModule'
}

// The attributes only some tags have.
const rnuk_tags = {
	'abbr':                     ['th', 'td']
	'charset':                  ['meta']
	'checked':                  ['input']
	'crossOrigin':              ['script', 'img', 'video', 'audio', 'link', 'image']
	'displaystyle':             ['math']
	'download':                 ['a', 'area']
	'fill':                     ['altGlyph', 'circle', 'ellipse', 'g', 'line', 'marker', 'mask',
		'path', 'polygon', 'polyline', 'rect', 'svg', 'symbol', 'text', 'textPath', 'tref', 'tspan',
		'use', 'animate', 'animateColor', 'animateMotion', 'animateTransform', 'set']
	'focusable':                ['svg']
	'imageSizes':               ['link']
	'imageSrcSet':              ['link']
	'property':                 ['meta']
	'viewBox':                  ['marker', 'pattern', 'svg', 'symbol', 'view']
	'as':                       ['link']
	'align':                    ['applet', 'caption', 'col', 'colgroup', 'hr', 'iframe', 'img',
		'table', 'tbody', 'td', 'tfoot', 'th', 'thead', 'tr']
	'valign':                   ['tr', 'td', 'th', 'thead', 'tbody', 'tfoot', 'colgroup', 'col']
	'noModule':                 ['script']
	'onAbort':                  ['audio', 'video']
	'onCancel':                 ['dialog']
	'onCanPlay':                ['audio', 'video']
	'onCanPlayThrough':         ['audio', 'video']
	'onClose':                  ['dialog']
	'onDurationChange':         ['audio', 'video']
	'onEmptied':                ['audio', 'video']
	'onEncrypted':              ['audio', 'video']
	'onEnded':                  ['audio', 'video']
	'onError':                  ['audio', 'video', 'img', 'link', 'source', 'script', 'picture',
		'iframe']
	'onLoad':                   ['script', 'img', 'link', 'picture', 'iframe', 'object', 'source']
	'onLoadedData':             ['audio', 'video']
	'onLoadedMetadata':         ['audio', 'video']
	'onLoadStart':              ['audio', 'video']
	'onPause':                  ['audio', 'video']
	'onPlay':                   ['audio', 'video']
	'onPlaying':                ['audio', 'video']
	'onProgress':               ['audio', 'video']
	'onRateChange':             ['audio', 'video']
	'onResize':                 ['audio', 'video']
	'onSeeked':                 ['audio', 'video']
	'onSeeking':                ['audio', 'video']
	'onStalled':                ['audio', 'video']
	'onSuspend':                ['audio', 'video']
	'onTimeUpdate':             ['audio', 'video']
	'onVolumeChange':           ['audio', 'video']
	'onWaiting':                ['audio', 'video']
	'autoPictureInPicture':     ['video']
	'controls':                 ['audio', 'video']
	'controlsList':             ['audio', 'video']
	'disablePictureInPicture':  ['video']
	'disableRemotePlayback':    ['audio', 'video']
	'loop':                     ['audio', 'video']
	'muted':                    ['audio', 'video']
	'playsInline':              ['video']
	'allowFullScreen':          ['iframe', 'video']
	'webkitAllowFullScreen':    ['iframe', 'video']
	'mozAllowFullScreen':       ['iframe', 'video']
	'poster':                   ['video']
	'preload':                  ['audio', 'video']
	'scrolling':                ['iframe']
	'returnValue':              ['dialog']
	'webkitDirectory':          ['input']
	'shadowrootmode':           ['template']
	'shadowrootclonable':       ['template']
	'shadowrootdelegatesfocus': ['template']
	'shadowrootserializable':   ['template']
	'transform-origin':         ['rect']
}

const rnuk_any_case = ['charset', 'allowFullScreen', 'webkitAllowFullScreen', 'mozAllowFullScreen',
	'webkitDirectory', 'popoverTarget', 'popoverTargetAction']

const rnuk_aria = ['aria-atomic', 'aria-braillelabel', 'aria-brailleroledescription', 'aria-busy',
	'aria-controls', 'aria-current', 'aria-describedby', 'aria-description', 'aria-details',
	'aria-disabled', 'aria-dropeffect', 'aria-errormessage', 'aria-flowto', 'aria-grabbed',
	'aria-haspopup', 'aria-hidden', 'aria-invalid', 'aria-keyshortcuts', 'aria-label', 'aria-labelledby',
	'aria-live', 'aria-owns', 'aria-relevant', 'aria-roledescription', 'aria-autocomplete',
	'aria-checked', 'aria-expanded', 'aria-level', 'aria-modal', 'aria-multiline',
	'aria-multiselectable', 'aria-orientation', 'aria-placeholder', 'aria-pressed', 'aria-readonly',
	'aria-required', 'aria-selected', 'aria-sort', 'aria-valuemax', 'aria-valuemin', 'aria-valuenow',
	'aria-valuetext', 'aria-activedescendant', 'aria-colcount', 'aria-colindex', 'aria-colindextext',
	'aria-colspan', 'aria-posinset', 'aria-rowcount', 'aria-rowindex', 'aria-rowindextext',
	'aria-rowspan', 'aria-setsize']

// The properties of React 16.4 on.
const rnuk_pointer_names = ['onGotPointerCapture', 'onGotPointerCaptureCapture', 'onLostPointerCapture',
	'onLostPointerCaptureCapture', 'onPointerCancel', 'onPointerCancelCapture', 'onPointerDown',
	'onPointerDownCapture', 'onPointerEnter', 'onPointerEnterCapture', 'onPointerLeave',
	'onPointerLeaveCapture', 'onPointerMove', 'onPointerMoveCapture', 'onPointerOut',
	'onPointerOutCapture', 'onPointerOver', 'onPointerOverCapture', 'onPointerUp', 'onPointerUpCapture']

// The properties of the DOM and of React.
const rnuk_properties = ['accessKey', 'autoCapitalize', 'autoFocus', 'contentEditable', 'enterKeyHint',
	'exportParts', 'inputMode', 'itemID', 'itemRef', 'itemProp', 'itemScope', 'itemType', 'spellCheck',
	'tabIndex', 'acceptCharset', 'autoComplete', 'autoPlay', 'border', 'cellPadding', 'cellSpacing',
	'classID', 'codeBase', 'colSpan', 'contextMenu', 'dateTime', 'encType', 'formAction', 'formEncType',
	'formMethod', 'formNoValidate', 'formTarget', 'frameBorder', 'hrefLang', 'httpEquiv', 'imageSizes',
	'imageSrcSet', 'isMap', 'keyParams', 'keyType', 'marginHeight', 'marginWidth', 'maxLength',
	'mediaGroup', 'minLength', 'noValidate', 'onAnimationEnd', 'onAnimationIteration',
	'onAnimationStart', 'onBlur', 'onChange', 'onClick', 'onContextMenu', 'onCopy', 'onCompositionEnd',
	'onCompositionStart', 'onCompositionUpdate', 'onCut', 'onDoubleClick', 'onDrag', 'onDragEnd',
	'onDragEnter', 'onDragExit', 'onDragLeave', 'onError', 'onFocus', 'onInput', 'onKeyDown',
	'onKeyPress', 'onKeyUp', 'onLoad', 'onWheel', 'onDragOver', 'onDragStart', 'onDrop', 'onMouseDown',
	'onMouseEnter', 'onMouseLeave', 'onMouseMove', 'onMouseOut', 'onMouseOver', 'onMouseUp', 'onPaste',
	'onScroll', 'onSelect', 'onSubmit', 'onBeforeToggle', 'onToggle', 'onTransitionEnd', 'radioGroup',
	'readOnly', 'referrerPolicy', 'rowSpan', 'srcDoc', 'srcLang', 'srcSet', 'useMap', 'fetchPriority',
	'crossOrigin', 'accentHeight', 'alignmentBaseline', 'arabicForm', 'attributeName', 'attributeType',
	'baseFrequency', 'baselineShift', 'baseProfile', 'calcMode', 'capHeight', 'clipPathUnits',
	'clipPath', 'clipRule', 'colorInterpolation', 'colorInterpolationFilters', 'colorProfile',
	'colorRendering', 'contentScriptType', 'contentStyleType', 'diffuseConstant', 'dominantBaseline',
	'edgeMode', 'enableBackground', 'fillOpacity', 'fillRule', 'filterRes', 'filterUnits', 'floodColor',
	'floodOpacity', 'fontFamily', 'fontSize', 'fontSizeAdjust', 'fontStretch', 'fontStyle',
	'fontVariant', 'fontWeight', 'glyphName', 'glyphOrientationHorizontal', 'glyphOrientationVertical',
	'glyphRef', 'gradientTransform', 'gradientUnits', 'horizAdvX', 'horizOriginX', 'imageRendering',
	'kernelMatrix', 'kernelUnitLength', 'keyPoints', 'keySplines', 'keyTimes', 'lengthAdjust',
	'letterSpacing', 'lightingColor', 'limitingConeAngle', 'markerEnd', 'markerMid', 'markerStart',
	'markerHeight', 'markerUnits', 'markerWidth', 'maskContentUnits', 'maskUnits', 'mathematical',
	'numOctaves', 'overlinePosition', 'overlineThickness', 'panose1', 'paintOrder', 'pathLength',
	'patternContentUnits', 'patternTransform', 'patternUnits', 'pointerEvents', 'pointsAtX', 'pointsAtY',
	'pointsAtZ', 'preserveAlpha', 'preserveAspectRatio', 'primitiveUnits', 'refX', 'refY',
	'rendering-intent', 'repeatCount', 'repeatDur', 'requiredExtensions', 'requiredFeatures',
	'shapeRendering', 'specularConstant', 'specularExponent', 'spreadMethod', 'startOffset',
	'stdDeviation', 'stitchTiles', 'stopColor', 'stopOpacity', 'strikethroughPosition',
	'strikethroughThickness', 'strokeDasharray', 'strokeDashoffset', 'strokeLinecap', 'strokeLinejoin',
	'strokeMiterlimit', 'strokeOpacity', 'strokeWidth', 'surfaceScale', 'systemLanguage', 'tableValues',
	'targetX', 'targetY', 'textAnchor', 'textDecoration', 'textRendering', 'textLength',
	'transformOrigin', 'underlinePosition', 'underlineThickness', 'unicodeBidi', 'unicodeRange',
	'unitsPerEm', 'vAlphabetic', 'vHanging', 'vIdeographic', 'vMathematical', 'vectorEffect', 'vertAdvY',
	'vertOriginX', 'vertOriginY', 'viewBox', 'viewTarget', 'wordSpacing', 'writingMode', 'xHeight',
	'xChannelSelector', 'xlinkActuate', 'xlinkArcrole', 'xlinkHref', 'xlinkRole', 'xlinkShow',
	'xlinkTitle', 'xlinkType', 'xmlBase', 'xmlLang', 'xmlnsXlink', 'xmlSpace', 'yChannelSelector',
	'zoomAndPan', 'autoCorrect', 'autoSave', 'className', 'dangerouslySetInnerHTML', 'defaultValue',
	'defaultChecked', 'htmlFor', 'onBeforeInput', 'onInvalid', 'onReset', 'onTouchCancel', 'onTouchEnd',
	'onTouchMove', 'onTouchStart', 'suppressContentEditableWarning', 'suppressHydrationWarning',
	'onAbort', 'onCanPlay', 'onCanPlayThrough', 'onDurationChange', 'onEmptied', 'onEncrypted',
	'onEnded', 'onLoadedData', 'onLoadedMetadata', 'onLoadStart', 'onPause', 'onPlay', 'onPlaying',
	'onProgress', 'onRateChange', 'onResize', 'onSeeked', 'onSeeking', 'onStalled', 'onSuspend',
	'onTimeUpdate', 'onVolumeChange', 'onWaiting', 'onCopyCapture', 'onCutCapture', 'onPasteCapture',
	'onCompositionEndCapture', 'onCompositionStartCapture', 'onCompositionUpdateCapture',
	'onFocusCapture', 'onBlurCapture', 'onChangeCapture', 'onBeforeInputCapture', 'onInputCapture',
	'onResetCapture', 'onSubmitCapture', 'onInvalidCapture', 'onLoadCapture', 'onErrorCapture',
	'onKeyDownCapture', 'onKeyPressCapture', 'onKeyUpCapture', 'onAbortCapture', 'onCanPlayCapture',
	'onCanPlayThroughCapture', 'onDurationChangeCapture', 'onEmptiedCapture', 'onEncryptedCapture',
	'onEndedCapture', 'onLoadedDataCapture', 'onLoadedMetadataCapture', 'onLoadStartCapture',
	'onPauseCapture', 'onPlayCapture', 'onPlayingCapture', 'onProgressCapture', 'onRateChangeCapture',
	'onSeekedCapture', 'onSeekingCapture', 'onStalledCapture', 'onSuspendCapture', 'onTimeUpdateCapture',
	'onVolumeChangeCapture', 'onWaitingCapture', 'onSelectCapture', 'onTouchCancelCapture',
	'onTouchEndCapture', 'onTouchMoveCapture', 'onTouchStartCapture', 'onScrollCapture',
	'onWheelCapture', 'onAnimationEndCapture', 'onAnimationStartCapture', 'onTransitionEndCapture',
	'onAuxClick', 'onAuxClickCapture', 'onClickCapture', 'onContextMenuCapture', 'onDoubleClickCapture',
	'onDragCapture', 'onDragEndCapture', 'onDragEnterCapture', 'onDragExitCapture', 'onDragLeaveCapture',
	'onDragOverCapture', 'onDragStartCapture', 'onDropCapture', 'onMouseDownCapture',
	'onMouseMoveCapture', 'onMouseOutCapture', 'onMouseOverCapture', 'onMouseUpCapture',
	'autoPictureInPicture', 'controlsList', 'disablePictureInPicture', 'disableRemotePlayback',
	'popoverTarget', 'popoverTargetAction', 'dir', 'draggable', 'hidden', 'id', 'lang', 'nonce',
	'part', 'slot', 'style', 'title', 'translate', 'inert', 'accept', 'action', 'allow', 'alt',
	'as', 'async', 'buffered', 'capture', 'challenge', 'cite', 'code', 'cols', 'content', 'coords',
	'csp', 'data', 'decoding', 'default', 'defer', 'disabled', 'form', 'headers', 'height', 'high',
	'href', 'icon', 'importance', 'integrity', 'kind', 'label', 'language', 'loading', 'list',
	'loop', 'low', 'manifest', 'max', 'media', 'method', 'min', 'multiple', 'muted', 'name', 'open',
	'optimum', 'pattern', 'ping', 'placeholder', 'poster', 'preload', 'profile', 'rel', 'required',
	'reversed', 'role', 'rows', 'sandbox', 'scope', 'seamless', 'selected', 'shape', 'size', 'sizes',
	'span', 'src', 'start', 'step', 'summary', 'target', 'type', 'value', 'width', 'wmode', 'wrap',
	'accumulate', 'additive', 'alphabetic', 'amplitude', 'ascent', 'azimuth', 'bbox', 'begin',
	'bias', 'by', 'clip', 'color', 'cursor', 'cx', 'cy', 'd', 'decelerate', 'descent', 'direction',
	'display', 'divisor', 'dur', 'dx', 'dy', 'elevation', 'end', 'exponent', 'fill', 'filter',
	'format', 'from', 'fr', 'fx', 'fy', 'g1', 'g2', 'hanging', 'ideographic', 'in', 'in2', 'intercept',
	'k', 'k1', 'k2', 'k3', 'k4', 'kerning', 'local', 'mask', 'mode', 'offset', 'opacity', 'operator',
	'order', 'orient', 'orientation', 'origin', 'overflow', 'path', 'points', 'r', 'radius', 'restart',
	'result', 'rotate', 'rx', 'ry', 'scale', 'seed', 'slope', 'spacing', 'speed', 'stemh', 'stemv',
	'string', 'stroke', 'to', 'transform', 'u1', 'u2', 'unicode', 'values', 'version', 'visibility',
	'widths', 'x', 'x1', 'x2', 'xmlns', 'y', 'y1', 'y2', 'z', 'property', 'ref', 'key', 'children',
	'results', 'security', 'controls', 'popover']

const rnuk_by_lower = rnuk_index(rnuk_properties)

// rnuk_index are the names by their lower case.
fn rnuk_index(list []string) map[string]string {
	mut out := map[string]string{}
	for name in list {
		out[name.to_lower_ascii()] = name
	}
	return out
}

// rnuk_standard_name is getStandardName, '' for none.
fn (f &ReaFile) rnuk_standard_name(name string) string {
	if standard := rnuk_names[name] {
		return standard
	}
	lower := vue_js_to_lower(name)
	if standard := rnuk_by_lower[lower] {
		return standard
	}
	if !f.version_at_least(16, 1, 0) {
		return if lower == 'allowtransparency' { 'allowTransparency' } else { '' }
	}
	if f.version_at_least(16, 4, 0) {
		for standard in rnuk_pointer_names {
			if standard.to_lower_ascii() == lower {
				return standard
			}
		}
		if lower == 'precedence' && f.version_at_least(19, 0, 0) {
			return 'precedence'
		}
	}
	return ''
}

// rnuk_is_data is isValidDataAttribute.
fn rnuk_is_data(name string) bool {
	return name.starts_with('data-') && !name.contains(':')
		&& !name.to_lower_ascii().starts_with('data-xml')
}

fn (mut c Checker) lint_react_no_unknown_property(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := option_object_of(react_no_unknown_property, c.rule_options(react_no_unknown_property))
	ignored := options.string_list('ignore')!
	data_lowercase := rea_flag(options.values, 'requireDataLowercase', false)
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_attribute {
			continue
		}
		stats.checked++
		opening := t.nodes[node].parent
		tag := rh_child(t, opening, .name)
		tag_name := rh_name(t, tag)
		attribute := rh_child(t, node, .name)
		actual := rh_text(t, attribute)
		if actual in ignored || rh_is(t, tag, .jsx_member_expression) {
			continue
		}
		lower := vue_js_to_lower(actual)
		mut name := actual
		for other in rnuk_any_case {
			if other.to_lower_ascii() == lower {
				name = other
				break
			}
		}
		finding := Finding{
			stmt: c.es_tree_position(t, node)
		}
		if rnuk_is_data(name) {
			if data_lowercase && lower != name {
				findings << Finding{
					...finding
					message_id: 'dataLowercaseRequired'
					data:       {
						'name':          actual
						'lowerCaseName': lower
					}
				}
			}
			continue
		}
		// A tag of the DOM, and no custom element.
		if name in rnuk_aria || tag_name in ['', 'fbt', 'fbs'] || tag_name[0] < `a`
			|| tag_name[0] > `z` || tag_name.contains('-')
			|| jau_attributes(t, opening).any(rh_name(t, rh_child(t, it, .name)) == 'is') {
			continue
		}
		if tags := rnuk_tags[name] {
			if tag_name !in tags {
				findings << Finding{
					...finding
					message_id: 'invalidPropOnTag'
					data:       {
						'name':        actual
						'tagName':     tag_name
						'allowedTags': tags.join(', ')
					}
				}
			}
			continue
		}
		standard := f.rnuk_standard_name(name)
		if standard == name {
			continue
		}
		if standard == '' {
			findings << Finding{
				...finding
				message_id: 'unknownProp'
				data:       {
					'name': actual
				}
			}
			continue
		}
		findings << Finding{
			...finding
			message_id: 'unknownPropWithStandardName'
			data:       {
				'name':         actual
				'standardName': standard
			}
			has_fix:    true
			fix:        Fix{
				start: t.nodes[attribute].start
				end:   t.nodes[attribute].end
				text:  standard
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

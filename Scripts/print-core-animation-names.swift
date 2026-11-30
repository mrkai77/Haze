#!/usr/bin/env swift

// Prints the byte arrays in Sources/Haze/CoreAnimationNames.swift
// Run with: swift Scripts/print-core-animation-names.swift

let names: [(field: String, name: String)] = [
    ("backdropClassName", "CABackdropLayer"),
    ("filterClassName", "CAFilter"),
    ("filterFactory", "filterWithType:"),
    ("blurType", "variableBlur"),
    ("radiusKey", "inputRadius"),
    ("maskKey", "inputMaskImage"),
    ("normalizeEdgesKey", "inputNormalizeEdges"),
    ("windowAwarenessKey", "windowServerAware"),
    ("inPlaceFilteringKey", "allowsInPlaceFiltering"),
    ("groupBlendingKey", "allowsGroupBlending"),
    ("groupOpacityKey", "allowsGroupOpacity"),
    ("edgeAntialiasingKey", "allowsEdgeAntialiasing"),
    ("occludedBlursKey", "disablesOccludedBackdropBlurs"),
    ("offscreenGroupsKey", "ignoresOffscreenGroups"),
    ("bleedKey", "bleedAmount"),
    ("fillRadiusKey", "inputBlurFillBlurRadius"),
    ("fillLightenKey", "inputBlurFillLightenOpacity"),
    ("fillDarkenKey", "inputBlurFillDarkenOpacity"),
    ("fillNormalKey", "inputBlurFillNormalOpacity")
]

let lineWidth = 104
let indent = "        "

/// Each byte XORed with 0xA7, as `0xNN`
func encoded(_ name: String) -> [String] {
    name.utf8.map { byte in
        let hex = String(byte ^ 0xA7, radix: 16, uppercase: true)
        return "0x" + (hex.count < 2 ? "0" + hex : hex)
    }
}

/// Comma-separated, filling each line up to `lineWidth`
func wrapped(_ bytes: [String]) -> [String] {
    var lines: [String] = []
    var line = indent

    for (index, byte) in bytes.enumerated() {
        let word = index < bytes.count - 1 ? byte + "," : byte
        if line == indent {
            line += word
        } else if line.count + 1 + word.count <= lineWidth {
            line += " " + word
        } else {
            lines.append(line)
            line = indent + word
        }
    }

    lines.append(line)
    return lines
}

for (field, name) in names {
    let (start, end) = field == "filterFactory"
        ? ("NSSelectorFromString(decode([", "]))")
        : ("decode([", "])")

    print("    static let \(field) = \(start)")
    wrapped(encoded(name)).forEach { print($0) }
    print("    \(end)")
}

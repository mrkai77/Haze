//
//  VariableBlurEngine.swift
//  Haze
//
//  Created by Kai Azim on 2025-11-14.
//

import CoreImage

/// Manages a variable blur `CAFilter` object, and exposes a type-safe API.
@MainActor
public final class VariableBlurEngine {
    /// The `CAFilter` object that is managed by this class.
    let filter: NSObject?

    /// The max blur radius of the variable blur effect.
    public private(set) var maxBlurRadius: CGFloat?

    /// The image to use as the mask for this variable blur effect.
    public private(set) var maskImage: CGImage?

    /// The blur fill laid over the variable blur, or `nil` for none
    public private(set) var blurFill: BlurFill?

    /// Counts changes to the filter, so a view showing it knows to apply it again
    private(set) var revision = 0

    /// Initializes a new `VariableBlurEngine`
    /// - Parameter maxBlurRadius: The max blur radius of the variable blur effect.
    public init(maxBlurRadius: CGFloat) {
        self.filter = Self.makeVariableBlurFilter()
        setMaxBlurRadius(to: maxBlurRadius)
    }

    /// Updates the max blur radius of the variable blur effect and automatically triggers a re-render of the associated view.
    /// - Parameter radius: The max blur radius of the variable blur effect.
    public func setMaxBlurRadius(to radius: CGFloat) {
        guard let filter, maxBlurRadius != radius else { return }
        filter.setValue(radius, forKey: CoreAnimationNames.radiusKey)
        maxBlurRadius = radius
        revision += 1
    }

    /// Updates the mask image of the variable blur effect and automatically triggers a re-render of the associated view.
    /// - Parameter image: The image to use as the mask for this variable blur effect.
    public func setMaskImage(to image: CGImage) {
        // Each mask is drawn into a new image, so comparing identity is enough and skips comparing pixels
        guard filter != nil, maskImage !== image else { return }
        maskImage = image
        applyMaskImage()
    }

    /// Updates the blur fill laid over the variable blur and automatically triggers a re-render of the associated view.
    /// Blur fill is only available on macOS 27 and iOS 27, and does nothing before them
    /// - Parameter fill: The blur fill, or `nil` for none.
    public func setBlurFill(to fill: BlurFill?) {
        guard #available(macOS 27.0, iOS 27.0, *), let filter, blurFill != fill else { return }
        blurFill = fill

        filter.setValue(fill?.radius, forKey: CoreAnimationNames.fillRadiusKey)
        filter.setValue(fill?.lightenOpacity, forKey: CoreAnimationNames.fillLightenKey)
        filter.setValue(fill?.darkenOpacity, forKey: CoreAnimationNames.fillDarkenKey)
        filter.setValue(fill?.normalOpacity, forKey: CoreAnimationNames.fillNormalKey)

        // The mask's channels mean something else with blur fill
        applyMaskImage()
    }

    /// Without blur fill, the filter takes the blur's strength from the mask's alpha. With it, from red,
    /// and the fill's strength from green, so the mask is copied into those for the fill to follow the blur
    private func applyMaskImage() {
        guard let filter, let maskImage else { return }
        let image = blurFill == nil ? maskImage : Self.channelMask(from: maskImage) ?? maskImage
        filter.setValue(image, forKey: CoreAnimationNames.maskKey)
        revision += 1
    }

    private static func channelMask(from mask: CGImage) -> CGImage? {
        let alpha = CIVector(x: 0, y: 0, z: 0, w: 1)
        let none = CIVector(x: 0, y: 0, z: 0, w: 0)
        let input = CIImage(cgImage: mask)
        let filter = CIFilter.colorMatrix()
        filter.inputImage = input
        filter.rVector = alpha
        filter.gVector = alpha
        filter.bVector = none
        filter.aVector = none
        filter.biasVector = CIVector(x: 0, y: 0, z: 0, w: 1)

        // The opaque alpha reaches past the mask, so it's cropped back to it. Written in linear color, as alpha is,
        // so the channels keep the mask's values rather than being gamma encoded, which would cut the blur off early
        guard
            let image = filter.outputImage?.cropped(to: input.extent),
            let linear = CGColorSpace(name: CGColorSpace.linearSRGB)
        else {
            return nil
        }
        return HazeRenderer.context.createCGImage(image, from: image.extent, format: .RGBA8, colorSpace: linear)
    }

    private static func makeVariableBlurFilter() -> NSObject? {
        let filterWithTypeSelector = CoreAnimationNames.filterFactory

        guard
            let caFilterClass = NSClassFromString(CoreAnimationNames.filterClassName) as AnyObject as? NSObject,
            caFilterClass.responds(to: filterWithTypeSelector),
            let variableBlur = caFilterClass
            .perform(filterWithTypeSelector, with: CoreAnimationNames.blurType)
            .takeUnretainedValue() as? NSObject
        else {
            return nil
        }

        variableBlur.setValue(true, forKey: CoreAnimationNames.normalizeEdgesKey)
        return variableBlur
    }
}

public extension VariableBlurEngine {
    /// A broader blur laid over the variable blur, which keeps the color of what's behind showing through rather
    /// than muddying it. Lightening, darkening and normal blending each lay a share of it over the blur
    struct BlurFill: Equatable, Sendable {
        /// The radius of the broader blur
        public var radius: CGFloat
        /// How much of it lightens what's behind, from 0 to 1
        public var lightenOpacity: CGFloat
        /// How much of it darkens what's behind, from 0 to 1
        public var darkenOpacity: CGFloat
        /// How much of it is laid over normally, from 0 to 1
        public var normalOpacity: CGFloat

        public init(radius: CGFloat, lightenOpacity: CGFloat, darkenOpacity: CGFloat, normalOpacity: CGFloat) {
            self.radius = radius
            self.lightenOpacity = lightenOpacity
            self.darkenOpacity = darkenOpacity
            self.normalOpacity = normalOpacity
        }
    }
}

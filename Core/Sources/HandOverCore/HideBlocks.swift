import Foundation

/// The "Hide" mark: the part of the picture under it becomes coarse blocks.
public enum HideBlocks {
    /// Block size in picture pixels: the shorter side of the whole picture divided by 60 (whole pixels, rounded down), never under 10.
    public static func blockSize(width: Int, height: Int) -> Int {
        max(10, min(width, height) / 60)
    }
}

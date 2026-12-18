import SwiftUI

/// Bluetooth uses the original bundled mark.
struct SymbolImage: View {
    let name: String
    let size: CGFloat
    var monochrome = false

    var body: some View {
        if name == "bluetooth" {
            if monochrome {
                Image(name)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
            } else {
                Image(name)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
            }
        } else {
            Image(oncast: name)
                .font(.system(size: size, weight: .regular))
                .symbolRenderingMode(monochrome ? .monochrome : .hierarchical)
        }
    }
}

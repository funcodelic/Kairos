//
//  SegmentedTabs.swift
//  Kairos
//
//  A segmented control with a settable label font. The system segmented Picker
//  ignores .font on macOS, so its labels can't be made title2; this is the same
//  idea built from plain SwiftUI buttons.
//

import SwiftUI

struct SegmentedTabs<Value: Hashable>: View {
    let options: [Value]
    @Binding var selection: Value
    var font: Font = .title2
    let title: (Value) -> String

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    selection = option
                } label: {
                    Text(title(option))
                        .font(font)
                        .foregroundStyle(isSelected ? Color.white : Color.secondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 4)
                        .background(isSelected ? Color.white.opacity(0.22) : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
    }
}

#Preview {
    @Previewable @State var selection = "Performance"
    SegmentedTabs(options: ["Personal", "Performance", "Professional"], selection: $selection) { $0 }
        .padding()
        .background(.black)
}

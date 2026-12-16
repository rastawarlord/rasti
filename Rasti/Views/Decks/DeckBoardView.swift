//
//  DeckBoardView.swift
//  Rasti
//
//  A free-placement canvas of deck tiles. Press and hold a tile to arrange:
//  tiles wiggle, can be dragged anywhere and resized. Tiles never overlap: a
//  tile that lands on another moves to the nearest free space when dropped,
//  and again when Done is tapped. The canvas scrolls in both directions and
//  pinches to zoom. Layout is stored on this phone only.
//

import SwiftUI

struct BoardRect: Codable, Equatable {
    var x: Double
    var y: Double
    var w: Double
    var h: Double

    func overlaps(_ other: BoardRect) -> Bool {
        x < other.x + other.w && other.x < x + w && y < other.y + other.h && other.y < y + h
    }
}

enum DeckBoardStore {
    static let key = "deckBoardLayout2"

    static func load() -> [String: BoardRect] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [:] }
        return (try? JSONDecoder().decode([String: BoardRect].self, from: data)) ?? [:]
    }

    static func save(_ layout: [String: BoardRect]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(layout), forKey: key)
    }
}

struct DeckBoardView: View {
    let decks: [Deck]
    @Binding var arranging: Bool

    private let margin: Double = 12
    private let defaultW: Double = 180
    private let defaultH: Double = 120
    private let minW: Double = 140
    private let maxW: Double = 360
    private let minH: Double = 100
    private let maxH: Double = 260
    private let searchStep: Double = 10
    private let spare: Double = 400

    @State private var layout: [String: BoardRect] = DeckBoardStore.load()
    @State private var movingID: String?
    @State private var moveOffset: CGSize = .zero
    @State private var resizingID: String?
    @State private var resizeOffset: CGSize = .zero
    @State private var wiggle = false
    @State private var zoom: CGFloat = 1.0
    @GestureState private var pinch: CGFloat = 1.0

    private var scale: CGFloat { min(max(zoom * pinch, 0.5), 2.0) }

    var body: some View {
        GeometryReader { geo in
            let canvas = canvasSize(minWidth: Double(geo.size.width))
            ScrollView([.horizontal, .vertical]) {
                ZStack(alignment: .topLeading) {
                    Color.clear.frame(width: canvas.width, height: canvas.height)
                    ForEach(decks) { deck in
                        card(for: deck)
                    }
                }
                .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: canvas.width * scale, height: canvas.height * scale, alignment: .topLeading)
            }
            .simultaneousGesture(
                MagnificationGesture()
                    .updating($pinch) { value, state, _ in state = value }
                    .onEnded { value in zoom = min(max(zoom * value, 0.5), 2.0) }
            )
        }
        .appPageBackground()
        .onAppear(perform: fillMissing)
        .onChange(of: decks.map(\.id)) { _, _ in fillMissing() }
        .onChange(of: arranging) { _, on in
            withAnimation(on ? .easeInOut(duration: 0.12).repeatForever(autoreverses: true) : .default) {
                wiggle = on
            }
            if !on { resolveOverlaps() }
        }
    }

    // MARK: - Canvas size

    private func canvasSize(minWidth: Double) -> CGSize {
        let right = layout.values.map { $0.x + $0.w }.max() ?? 0
        let bottom = layout.values.map { $0.y + $0.h }.max() ?? 0
        return CGSize(width: max(minWidth, right + spare), height: max(minWidth, bottom + spare))
    }

    // MARK: - Cards

    @ViewBuilder
    private func card(for deck: Deck) -> some View {
        let id = deck.id.uuidString
        let r = layout[id] ?? BoardRect(x: margin, y: margin, w: defaultW, h: defaultH)
        let isMoving = movingID == id
        let isResizing = resizingID == id
        let dx = isMoving ? moveOffset.width / scale : 0
        let dy = isMoving ? moveOffset.height / scale : 0
        let w = r.w + (isResizing ? resizeOffset.width / scale : 0)
        let h = r.h + (isResizing ? resizeOffset.height / scale : 0)
        let accent = Color(hex: deck.theme.accentHex)

        Group {
            if arranging {
                tileBody(deck: deck, accent: accent)
                    .gesture(moveGesture(id: id, rect: r))
            } else {
                NavigationLink(value: deck) {
                    tileBody(deck: deck, accent: accent)
                }
                .buttonStyle(.plain)
                // Press and hold to start arranging, like an iOS app icon.
                .simultaneousGesture(
                    LongPressGesture(minimumDuration: 0.4).onEnded { _ in arranging = true }
                )
            }
        }
        .frame(width: w, height: h)
        .overlay(alignment: .bottomTrailing) {
            if arranging { resizeHandle(id: id, rect: r, accent: accent) }
        }
        .rotationEffect(.degrees(arranging && !isMoving && !isResizing ? (wiggle ? 1.2 : -1.2) : 0))
        .offset(x: r.x + dx, y: r.y + dy)
        .zIndex(isMoving || isResizing ? 1 : 0)
    }

    private func tileBody(deck: Deck, accent: Color) -> some View {
        let counts = DeckStats.counts(for: deck, now: .now)
        return VStack(alignment: .leading, spacing: 6) {
            Text(deck.name).font(.headline).lineLimit(2)
            if !deck.deckDescription.isEmpty {
                Text(deck.deckDescription).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 0)
            Text("\(counts.new) new · \(counts.learning) learning · \(counts.due) due")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(accent.opacity(0.18), in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(accent.opacity(arranging ? 0.9 : 0), lineWidth: 2)
        )
    }

    private func resizeHandle(id: String, rect: BoardRect, accent: Color) -> some View {
        Image(systemName: "arrow.up.left.and.arrow.down.right")
            .font(.caption.weight(.bold))
            .padding(6)
            .background(accent, in: Circle())
            .foregroundStyle(.white)
            .padding(4)
            .gesture(
                // Global space: the handle moves as the tile grows, so local translation would lag.
                DragGesture(coordinateSpace: .global)
                    .onChanged { value in
                        resizingID = id
                        resizeOffset = value.translation
                    }
                    .onEnded { value in
                        let newW = min(max(rect.w + value.translation.width / scale, minW), maxW)
                        let newH = min(max(rect.h + value.translation.height / scale, minH), maxH)
                        let wanted = BoardRect(x: rect.x, y: rect.y, w: newW, h: newH)
                        layout[id] = nearestFree(id, wanted, against: layout)
                        DeckBoardStore.save(layout)
                        resizingID = nil
                        resizeOffset = .zero
                    }
            )
    }

    private func moveGesture(id: String, rect: BoardRect) -> some Gesture {
        // Global space: the tile moves under the finger, so local translation would only
        // report about half the distance.
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .onChanged { value in
                movingID = id
                moveOffset = value.translation
            }
            .onEnded { value in
                let wanted = BoardRect(
                    x: max(0, rect.x + value.translation.width / scale),
                    y: max(0, rect.y + value.translation.height / scale),
                    w: rect.w, h: rect.h)
                layout[id] = nearestFree(id, wanted, against: layout)
                DeckBoardStore.save(layout)
                movingID = nil
                moveOffset = .zero
            }
    }

    // MARK: - Placement (no overlaps)

    /// Returns the wanted spot if it is free, otherwise the nearest free spot.
    private func nearestFree(_ id: String, _ wanted: BoardRect, against others: [String: BoardRect]) -> BoardRect {
        func free(_ r: BoardRect) -> Bool {
            r.x >= 0 && r.y >= 0 && !others.contains { key, other in key != id && r.overlaps(other) }
        }
        if free(wanted) { return wanted }
        let maxX = (others.values.map { $0.x + $0.w }.max() ?? 0) + wanted.w + spare
        let maxY = (others.values.map { $0.y + $0.h }.max() ?? 0) + wanted.h + spare
        var best: BoardRect?
        var bestDistance = Double.infinity
        var y = 0.0
        while y <= maxY {
            var x = 0.0
            while x <= maxX {
                let candidate = BoardRect(x: x, y: y, w: wanted.w, h: wanted.h)
                if free(candidate) {
                    let distance = hypot(x - wanted.x, y - wanted.y)
                    if distance < bestDistance {
                        bestDistance = distance
                        best = candidate
                    }
                }
                x += searchStep
            }
            y += searchStep
        }
        return best ?? BoardRect(x: maxX, y: wanted.y, w: wanted.w, h: wanted.h)
    }

    /// Makes sure no two tiles overlap. Earlier tiles (top to bottom) keep their place.
    private func resolveOverlaps() {
        let order = layout.sorted { ($0.value.y, $0.value.x) < ($1.value.y, $1.value.x) }
        var settled: [String: BoardRect] = [:]
        for (id, rect) in order {
            settled[id] = nearestFree(id, rect, against: settled)
        }
        layout = settled
        DeckBoardStore.save(layout)
    }

    /// Gives every deck a spot. New decks go to the nearest free space from the top left.
    private func fillMissing() {
        var changed = false
        for deck in decks where layout[deck.id.uuidString] == nil {
            let start = BoardRect(x: margin, y: margin, w: defaultW, h: defaultH)
            layout[deck.id.uuidString] = nearestFree(deck.id.uuidString, start, against: layout)
            changed = true
        }
        if changed { DeckBoardStore.save(layout) }
    }
}

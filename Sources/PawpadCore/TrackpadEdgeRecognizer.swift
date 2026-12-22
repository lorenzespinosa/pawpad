// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
// Changed for Pawpad in 2026 by Lorenz Leslie Espinosa.

import Foundation

/// Reads contact frames from one trackpad and names the edge gestures in them.
///
/// Fingers that land together form a hand, and the hand moves as the average
/// of its fingers. A hand starts out undecided, holding every meaning its
/// landing spot allows, and movement or a lift settles on one of them. Nothing
/// the hand could still mean leaves it spent: it is ordinary pointing or
/// scrolling, and is ignored until it leaves the pad.
package struct TrackpadEdgeRecognizer {
    package enum Event: Equatable {
        case slideBegan(TrackpadSlider)
        /// Travel in millimetres since the last one: up, or right on the top edge.
        case slideMoved(TrackpadSlider, Double)
        case slideEnded(TrackpadSlider)
        /// A swipe along the bottom edge.
        case trackSwipe(right: Bool)
        case pulledDown
        case doubleTap(TrackpadSection)
    }

    package enum Timing {
        /// Fingers landing this close together are one hand.
        static let together = 0.07
        static let tapLongest = 0.22
        static let betweenTaps = 0.38
        /// A finger still for this long is resting, not starting something.
        static let resting = 0.3
        /// How long a slide waits for a finger the sensor lost.
        package static let regrip = 0.11
        /// Touches this soon after a key belong to a typing hand.
        static let afterKey = 0.6
        /// Tap to click reports its click shortly after the finger lifts.
        static let clickAfterTap = 0.3
    }

    package enum Travel {
        static let slide = 1.3
        static let tap = 1.8
        static let undecided = 4.0
        static let track = 14.0
        static let pull = 11.0
        static let regrip = 14.0
    }

    private struct Finger {
        var startX, startY, x, y: Double
        let landed: Double
        var lastPressed: Double
        var palm = false
    }

    private struct Meanings {
        var slider: TrackpadSlider?
        var track = false
        var pull = false
        /// One finger at the top, whose partner may still be landing.
        var awaitsPartner = false
        var section: TrackpadSection?
        var isEmpty: Bool { slider == nil && !track && !pull && !awaitsPartner && section == nil }
    }

    private struct Hand {
        var fingers: Set<Int32>
        let landed: Double
        var meanings: Meanings
    }

    private struct Slide {
        let slider: TrackpadSlider
        var fingers: Set<Int32>
        /// Where the hand last was, by finger, so one leaving never jumps the level.
        var last: [Int32: (x: Double, y: Double)]
        var lostAt: Double?
        var lostX = 0.0
        var lostY = 0.0
    }

    private enum State {
        case idle
        case undecided(Hand)
        case sliding(Slide)
        /// A one-shot gesture already ran; the hand has to leave first.
        case finished(Set<Int32>)
    }

    package var map: TrackpadEdgeMap
    private var state = State.idle
    private var fingers: [Int32: Finger] = [:]
    private var firstTap: (section: TrackpadSection, at: Double)?
    private var clicksHeldUntil = -Double.infinity

    package init(map: TrackpadEdgeMap) { self.map = map }

    package var isUndecided: Bool { if case .undecided = state { return true } else { return false } }

    package var isSliding: Bool { if case .sliding = state { return true } else { return false } }

    /// A page must not scroll under a slide, nor in the instant before one.
    package var holdsScrolling: Bool {
        switch state {
        case .sliding: return true
        case .undecided(let hand): return hand.meanings.slider != nil || hand.meanings.pull
        case .idle, .finished: return false
        }
    }

    /// A slide whose finger vanished ends on the clock, not on a frame.
    package var awaitsRegrip: Bool {
        if case .sliding(let slide) = state { return slide.lostAt != nil }
        return false
    }

    package var palms: Set<Int32> { Set(fingers.filter(\.value.palm).keys) }

    /// Whether a click arriving now is tap to click answering a section tap.
    /// The second finger of a double tap may already be down by then.
    package func swallowsClick(at time: Double) -> Bool { time <= clicksHeldUntil }

    /// Whether one of these touches down for the first time. A finger the
    /// sensor only sees coming has not landed yet.
    package func lands(_ contacts: [TrackpadContact]) -> Bool {
        contacts.contains { $0.pressed && fingers[$0.id] == nil }
    }

    /// A click nobody swallowed landed while the hand was undecided, so the
    /// hand is clicking or dragging, neither tapping nor sliding.
    package mutating func buttonPressed() {
        if case .undecided = state { state = .idle }
    }

    /// The slide has nothing to change, so its fingers go back to the page.
    package mutating func dropSlide() {
        if case .sliding = state { state = .idle }
    }

    /// Drops everything in progress, closing an open slide.
    package mutating func reset() -> [Event] {
        var events: [Event] = []
        if case .sliding(let slide) = state { events = [.slideEnded(slide.slider)] }
        state = .idle
        fingers = [:]
        firstTap = nil
        clicksHeldUntil = -.infinity
        return events
    }

    /// Ends a slide nobody took back up.
    package mutating func expire(at time: Double) -> [Event] {
        guard case .sliding(let slide) = state, let lostAt = slide.lostAt,
              time - lostAt > Timing.regrip else { return [] }
        state = .idle
        return [.slideEnded(slide.slider)]
    }

    /// `sinceKey` is the time since the last key press; `allowed` says whether
    /// a required modifier is held.
    package mutating func read(_ contacts: [TrackpadContact], at time: Double,
                       sinceKey: Double = .infinity, allowed: Bool = true) -> [Event] {
        var events = expire(at: time)
        let typing = map.settings.ignoresTyping && sinceKey < Timing.afterKey

        var landed: [Int32] = []
        for contact in contacts {
            if var finger = fingers[contact.id] {
                guard contact.pressed else { continue }
                finger.x = contact.x
                finger.y = contact.y
                finger.lastPressed = time
                if contact.isPalm { finger.palm = true }
                fingers[contact.id] = finger
            } else if contact.pressed {
                fingers[contact.id] = Finger(startX: contact.x, startY: contact.y,
                                             x: contact.x, y: contact.y,
                                             landed: time, lastPressed: time,
                                             palm: contact.isPalm)
                landed.append(contact.id)
            }
        }
        let present = Set(contacts.map(\.id))
        let lifted = fingers.filter { !present.contains($0.key) }
        fingers = fingers.filter { present.contains($0.key) }
        landed.removeAll { fingers[$0]?.palm == true }

        switch state {
        case .idle: break
        case .undecided(let hand): events += settle(hand, lifted: lifted, at: time, typing: typing)
        case .sliding(let slide): events += follow(slide, landed: &landed, at: time)
        case .finished(let hand):
            if hand.isDisjoint(with: present) { state = .idle }
        }
        if !landed.isEmpty { welcome(landed, at: time, permitted: allowed && !typing) }
        return events
    }

    // MARK: - Landing

    private mutating func welcome(_ landed: [Int32], at time: Double, permitted: Bool) {
        switch state {
        case .sliding, .finished: break
        case .undecided(let hand):
            if time - hand.landed <= Timing.together {
                take(up: hand.fingers.union(landed), since: hand.landed, permitted: permitted)
            } else if hand.fingers.allSatisfy({ isResting($0, at: time) }) {
                take(up: Set(landed), since: time, permitted: permitted)
            } else {
                state = .idle
            }
        case .idle:
            // The first finger of a scroll can land a moment before the
            // second; everything else on the pad has to be at rest.
            let others = fingers.filter { !landed.contains($0.key) && !$0.value.palm }.keys
            if others.allSatisfy({ isResting($0, at: time) }) {
                take(up: Set(landed), since: time, permitted: permitted)
            }
        }
    }

    private mutating func take(up ids: Set<Int32>, since time: Double, permitted: Bool) {
        let meanings = permitted ? self.meanings(of: ids) : Meanings()
        if meanings.isEmpty { state = .idle } else {
            state = .undecided(Hand(fingers: ids, landed: time, meanings: meanings))
        }
    }

    private func meanings(of ids: Set<Int32>) -> Meanings {
        let hand = ids.compactMap { fingers[$0] }
        var result = Meanings()
        guard let first = hand.first, hand.count <= 2 else { return result }
        let slider = map.slider(at: first.startX, first.startY)
        if hand.count == 1 {
            result.slider = slider
            result.track = map.inTrackStrip(first.startY)
            result.awaitsPartner = map.inPullStrip(first.startY)
            result.section = map.section(at: first.startX, first.startY)
        } else {
            // Two fingers side by side on the top edge are scrolling sideways.
            if map.settings.layout == .sides, slider != nil,
               hand.allSatisfy({ map.slider(at: $0.startX, $0.startY) == slider }) {
                result.slider = slider
            }
            if result.slider == nil { result.pull = hand.allSatisfy { map.inPullStrip($0.startY) } }
        }
        return result
    }

    // MARK: - Deciding

    private mutating func settle(_ hand: Hand, lifted: [Int32: Finger], at time: Double,
                                 typing: Bool) -> [Event] {
        let ids = hand.fingers
        if typing || ids.contains(where: { fingers[$0]?.palm == true || lifted[$0]?.palm == true }) {
            state = .idle
            return []
        }
        if ids.contains(where: { fingers[$0] == nil }) {
            state = .idle
            guard ids.count == 1, let section = hand.meanings.section,
                  let finger = ids.first.flatMap({ lifted[$0] }) else { return [] }
            return tapped(section, by: finger, at: time)
        }

        let members = ids.compactMap { fingers[$0] }
        let share = 1 / Double(members.count)
        let dx = members.reduce(0) { $0 + ($1.x - $1.startX) } * share * map.surface.width
        let dy = members.reduce(0) { $0 + ($1.y - $1.startY) } * share * map.surface.height
        let distance = (dx * dx + dy * dy).squareRoot()

        if let slider = hand.meanings.slider {
            let along = map.settings.layout == .sides ? dy : dx
            let across = map.settings.layout == .sides ? dx : dy
            if abs(along) >= Travel.slide, abs(along) > abs(across) {
                state = .sliding(Slide(slider: slider, fingers: ids, last: positions(of: ids)))
                return [.slideBegan(slider), .slideMoved(slider, along)]
            }
        }
        if hand.meanings.track, abs(dx) >= Travel.track, abs(dx) > 2 * abs(dy) {
            state = .finished(ids)
            return [.trackSwipe(right: dx > 0)]
        }
        if hand.meanings.pull, -dy >= Travel.pull, -dy > abs(dx) {
            state = .finished(ids)
            return [.pulledDown]
        }

        var next = hand
        if time - hand.landed > Timing.together { next.meanings.awaitsPartner = false }
        if distance > Travel.tap || time - hand.landed > Timing.tapLongest { next.meanings.section = nil }
        if distance > Travel.undecided {
            // Past this a slider would have caught it, and the other two only
            // go on while the hand keeps to their direction.
            next.meanings.slider = nil
            if abs(dx) <= 2 * abs(dy) { next.meanings.track = false }
            if dy >= 0 || abs(dx) > -dy { next.meanings.pull = false }
        }
        if next.meanings.isEmpty { state = .idle } else { state = .undecided(next) }
        return []
    }

    private mutating func tapped(_ section: TrackpadSection, by finger: Finger, at time: Double) -> [Event] {
        let dx = (finger.x - finger.startX) * map.surface.width
        let dy = (finger.y - finger.startY) * map.surface.height
        guard finger.lastPressed - finger.landed <= Timing.tapLongest,
              (dx * dx + dy * dy).squareRoot() <= Travel.tap else { return [] }
        clicksHeldUntil = time + Timing.clickAfterTap
        if let earlier = firstTap, earlier.section == section,
           finger.landed - earlier.at <= Timing.betweenTaps {
            firstTap = nil
            return [.doubleTap(section)]
        }
        firstTap = (section, time)
        return []
    }

    // MARK: - Sliding

    private mutating func follow(_ current: Slide, landed: inout [Int32], at time: Double) -> [Event] {
        var slide = current
        if slide.lostAt != nil {
            guard let id = landed.first(where: { regrips(slide, with: $0) }) else { return [] }
            landed.removeAll { $0 == id }
            slide.fingers = [id]
            slide.last = positions(of: [id])
            slide.lostAt = nil
            state = .sliding(slide)
            return []
        }

        let held = slide.fingers.filter { fingers[$0] != nil }
        guard !held.isEmpty else {
            let ends = Array(slide.last.values)
            slide.lostX = ends.reduce(0) { $0 + $1.x } / Double(max(ends.count, 1))
            slide.lostY = ends.reduce(0) { $0 + $1.y } / Double(max(ends.count, 1))
            slide.lostAt = time
            state = .sliding(slide)
            return []
        }
        // A palm can land as small as a fingertip and only then spread.
        if held.contains(where: { fingers[$0]?.palm == true }) {
            state = .idle
            return [.slideEnded(slide.slider)]
        }
        var travel = 0.0
        for id in held {
            guard let finger = fingers[id], let last = slide.last[id] else { continue }
            travel += map.settings.layout == .sides
                ? (finger.y - last.y) * map.surface.height
                : (finger.x - last.x) * map.surface.width
        }
        travel /= Double(held.count)
        slide.fingers = held
        slide.last = positions(of: held)
        state = .sliding(slide)
        return travel == 0 ? [] : [.slideMoved(slide.slider, travel)]
    }

    private func regrips(_ slide: Slide, with id: Int32) -> Bool {
        guard let finger = fingers[id] else { return false }
        let dx = (finger.x - slide.lostX) * map.surface.width
        let dy = (finger.y - slide.lostY) * map.surface.height
        return (dx * dx + dy * dy).squareRoot() <= Travel.regrip
    }

    // MARK: - Helpers

    private func positions(of ids: Set<Int32>) -> [Int32: (x: Double, y: Double)] {
        var result: [Int32: (x: Double, y: Double)] = [:]
        for id in ids { if let finger = fingers[id] { result[id] = (finger.x, finger.y) } }
        return result
    }

    private func isResting(_ id: Int32, at time: Double) -> Bool {
        guard let finger = fingers[id] else { return true }
        let dx = (finger.x - finger.startX) * map.surface.width
        let dy = (finger.y - finger.startY) * map.surface.height
        return time - finger.landed >= Timing.resting && (dx * dx + dy * dy).squareRoot() <= Travel.tap
    }
}

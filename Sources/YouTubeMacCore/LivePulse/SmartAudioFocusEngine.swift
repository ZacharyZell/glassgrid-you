import Foundation

/// Quantitative excitement rating for a live sporting event, clamped to `0...100`.
public struct GameExcitementScore: Equatable, Hashable, Sendable {
    public let score: Int
    public let reason: String
    public let isCrunchTime: Bool

    public init(score: Int, reason: String, isCrunchTime: Bool) {
        self.score = min(max(score, 0), 100)
        self.reason = reason
        self.isCrunchTime = isCrunchTime
    }
}

/// Candidate Multiview tile matched to a live game for Smart Live-Sports Audio Auto-Focus evaluation.
public struct SmartAudioFocusCandidate: Equatable, Hashable, Sendable {
    public let tabID: UUID
    public let slotIndex: Int
    public let game: LiveGame

    public init(tabID: UUID, slotIndex: Int, game: LiveGame) {
        self.tabID = tabID
        self.slotIndex = slotIndex
        self.game = game
    }
}

/// Reason why `SmartAudioFocusEngine.evaluate` held the current audio focus instead of switching.
public enum SmartAudioFocusHoldReason: Equatable, Sendable {
    case disabled
    case insufficientMatchedSlots
    case manualOverrideGrace(remainingSeconds: Double)
    case dwellLock(remainingSeconds: Double)
    case belowThreshold(bestScore: Int)
    case insufficientMargin(bestScore: Int, currentScore: Int)
    case alreadyFocused
}

/// Pure decision produced by `SmartAudioFocusEngine.evaluate`.
public enum SmartAudioFocusDecision: Equatable, Sendable {
    case switchTo(tabID: UUID, slotIndex: Int, score: GameExcitementScore, previousScore: Int)
    case hold(SmartAudioFocusHoldReason)
}

/// Pure, zero-network excitement scorer and anti-whipsaw audio hysteresis engine for Multiview sports walls.
public enum SmartAudioFocusEngine {
    public static let minimumSwitchScore = 75
    public static let minimumMarginOverCurrent = 15
    public static let dwellLockSeconds: TimeInterval = 45.0
    public static let manualOverrideGraceSeconds: TimeInterval = 90.0

    /// Evaluates excitement (`0...100`) from an already spoiler-delayed `LiveGame`.
    public static func score(game: LiveGame) -> GameExcitementScore {
        guard game.status == .live else {
            return GameExcitementScore(
                score: 0,
                reason: game.status == .halftime ? "Halftime" : "Not live",
                isCrunchTime: false
            )
        }

        let margin = abs(game.away.score - game.home.score)
        let period = game.period ?? 0
        let clockSeconds = parseClockSeconds(game.clock)
        let detailLower = game.statusDetail.lowercased()
        let swingBonus = hasRecentWinProbabilitySwing(in: game.espnWinProbHistory) ? 8 : 0

        let baseScore: Int
        let reason: String
        let isCrunchTime: Bool
        let isBlowout: Bool

        switch game.league {
        case .nfl, .ncaaf:
            if margin > 20 {
                isBlowout = true
                baseScore = max(5, 25 - min(20, margin - 20))
                reason = "Blowout"
                isCrunchTime = false
            } else {
                isBlowout = false
                let isOT = period >= 5 || detailLower.contains("ot") || detailLower.contains("overtime")
                let inRedZone = game.situation?.isRedZone == true
                if isOT {
                    baseScore = margin <= 8 ? 96 : 86
                    reason = inRedZone ? "OT Red Zone" : "Overtime"
                    isCrunchTime = true
                } else if period == 4 {
                    if margin <= 8 {
                        if inRedZone {
                            baseScore = (clockSeconds.map { $0 <= 300 } ?? true) ? 95 : 91
                            reason = "Red Zone · Q4"
                        } else if let sec = clockSeconds, sec <= 120 {
                            baseScore = 92
                            reason = "Two-Minute Drill · Q4"
                        } else if let sec = clockSeconds, sec <= 300 {
                            baseScore = 88
                            reason = "Late One-Score · Q4"
                        } else {
                            baseScore = 82
                            reason = "One-Score · Q4"
                        }
                        isCrunchTime = true
                    } else if margin <= 16 {
                        if inRedZone, let sec = clockSeconds, sec <= 300 {
                            baseScore = 80
                            reason = "Late Red Zone · Q4"
                            isCrunchTime = true
                        } else if margin <= 11, let sec = clockSeconds, sec <= 180 {
                            baseScore = 76
                            reason = "Late Q4"
                            isCrunchTime = true
                        } else {
                            baseScore = 58
                            reason = "Q4"
                            isCrunchTime = false
                        }
                    } else {
                        baseScore = 36
                        reason = "Q4"
                        isCrunchTime = false
                    }
                } else {
                    let closeness = margin <= 8 ? 52 : (margin <= 16 ? 38 : 24)
                    if inRedZone && margin <= 14 {
                        baseScore = closeness + 14
                        reason = "Red Zone"
                    } else {
                        baseScore = closeness
                        reason = margin <= 8 ? "Close Game" : "In Progress"
                    }
                    isCrunchTime = false
                }
            }

        case .nba, .ncaab:
            if margin > 20 {
                isBlowout = true
                baseScore = max(5, 25 - min(20, margin - 20))
                reason = "Blowout"
                isCrunchTime = false
            } else {
                isBlowout = false
                let finalRegPeriod = (game.league == .nba) ? 4 : 2
                let isOT = period > finalRegPeriod || detailLower.contains("ot") || detailLower.contains("overtime")
                if isOT {
                    baseScore = margin <= 6 ? 95 : (margin <= 10 ? 86 : 76)
                    reason = "Overtime"
                    isCrunchTime = true
                } else if period == finalRegPeriod {
                    if margin <= 5, let sec = clockSeconds, sec <= 120 {
                        baseScore = 94
                        reason = "Clutch Time"
                        isCrunchTime = true
                    } else if margin <= 8, let sec = clockSeconds, sec <= 300 {
                        baseScore = 86
                        reason = "Close Late"
                        isCrunchTime = true
                    } else if margin <= 8 {
                        baseScore = 78
                        reason = "Close Finish"
                        isCrunchTime = true
                    } else if margin <= 14 {
                        baseScore = 56
                        reason = "Late Period"
                        isCrunchTime = false
                    } else {
                        baseScore = 36
                        reason = "Late Period"
                        isCrunchTime = false
                    }
                } else {
                    baseScore = margin <= 6 ? 50 : (margin <= 14 ? 38 : 24)
                    reason = margin <= 6 ? "Close Game" : "In Progress"
                    isCrunchTime = false
                }
            }

        case .mlb:
            if margin >= 5 {
                isBlowout = true
                baseScore = max(5, 25 - min(20, (margin - 5) * 3))
                reason = "Blowout"
                isCrunchTime = false
            } else {
                isBlowout = false
                let hasRunners = !(game.situation?.runnersOnBaseText?.isEmpty ?? true)
                let runnersInScoring = (game.situation?.runnersOnBaseText?.contains("2nd") == true)
                    || (game.situation?.runnersOnBaseText?.contains("3rd") == true)
                let isExtras = period >= 10 || detailLower.contains("extra")
                if isExtras {
                    baseScore = margin <= 2 ? (runnersInScoring ? 96 : 92) : 80
                    reason = "Extra Innings"
                    isCrunchTime = true
                } else if period >= 8 {
                    if margin <= 1 {
                        baseScore = runnersInScoring ? 94 : (hasRunners ? 90 : 86)
                        reason = runnersInScoring ? "Late RISP · Close" : "Late & Close"
                        isCrunchTime = true
                    } else if margin <= 3 {
                        baseScore = runnersInScoring ? 86 : 80
                        reason = "Late Inning"
                        isCrunchTime = true
                    } else {
                        baseScore = 44
                        reason = "Late Inning"
                        isCrunchTime = false
                    }
                } else {
                    baseScore = margin <= 2 ? (runnersInScoring ? 56 : 46) : 30
                    reason = margin <= 2 ? "Close Game" : "In Progress"
                    isCrunchTime = false
                }
            }

        case .nhl:
            if margin >= 4 {
                isBlowout = true
                baseScore = max(5, 25 - min(20, (margin - 4) * 4))
                reason = "Blowout"
                isCrunchTime = false
            } else {
                isBlowout = false
                let isOT = period >= 4 || detailLower.contains("ot") || detailLower.contains("so") || detailLower.contains("shootout")
                if isOT {
                    baseScore = margin <= 1 ? 95 : 85
                    reason = detailLower.contains("so") || detailLower.contains("shootout") ? "Shootout" : "Overtime"
                    isCrunchTime = true
                } else if period == 3 {
                    if margin <= 1 {
                        baseScore = (clockSeconds.map { $0 <= 300 } ?? false) ? 91 : 84
                        reason = "One-Goal 3rd"
                        isCrunchTime = true
                    } else if margin == 2, let sec = clockSeconds, sec <= 180 {
                        baseScore = 78
                        reason = "Late 3rd"
                        isCrunchTime = true
                    } else {
                        baseScore = 52
                        reason = "3rd Period"
                        isCrunchTime = false
                    }
                } else {
                    baseScore = margin <= 1 ? 50 : 34
                    reason = margin <= 1 ? "Close Game" : "In Progress"
                    isCrunchTime = false
                }
            }

        case .mls, .epl:
            if margin >= 4 {
                isBlowout = true
                baseScore = max(5, 25 - min(20, (margin - 4) * 4))
                reason = "Blowout"
                isCrunchTime = false
            } else {
                isBlowout = false
                let minute = parseSoccerMinute(clock: game.clock, detail: detailLower)
                let isET = period >= 3
                    || detailLower.contains("pen")
                    || detailLower.contains("extra")
                    || detailLower.contains("et")
                if isET {
                    baseScore = margin <= 1 ? 95 : 82
                    reason = detailLower.contains("pen") ? "Penalties" : "Extra Time"
                    isCrunchTime = true
                } else if (period >= 2 && (minute ?? 0) >= 78) || (minute ?? 0) >= 78 {
                    if margin <= 1 {
                        baseScore = (minute ?? 0) >= 85 ? 90 : 83
                        reason = "Late Match"
                        isCrunchTime = true
                    } else {
                        baseScore = 52
                        reason = "Late Match"
                        isCrunchTime = false
                    }
                } else {
                    baseScore = margin <= 1 ? 46 : 30
                    reason = margin <= 1 ? "Close Match" : "In Progress"
                    isCrunchTime = false
                }
            }

        case .f1:
            isBlowout = false
            let remainingLaps = parseF1RemainingLaps(clock: game.clock, detail: detailLower)
            if detailLower.contains("final lap") || (remainingLaps.map { $0 <= 3 } ?? false) {
                baseScore = 91
                reason = "Final Laps"
                isCrunchTime = true
            } else if remainingLaps.map({ $0 <= 8 }) ?? false {
                baseScore = 82
                reason = "Closing Laps"
                isCrunchTime = true
            } else if period >= 45 {
                baseScore = 76
                reason = "Late Race"
                isCrunchTime = true
            } else {
                baseScore = 48
                reason = "Live Race"
                isCrunchTime = false
            }
        }

        let finalScore: Int
        if isBlowout {
            finalScore = min(baseScore, 25)
        } else {
            finalScore = min(max(baseScore + swingBonus, 0), 100)
        }

        let finalReason = (!isBlowout && swingBonus > 0 && finalScore >= minimumSwitchScore)
            ? "\(reason) · Win Prob Swing"
            : reason

        return GameExcitementScore(
            score: finalScore,
            reason: finalReason,
            isCrunchTime: isCrunchTime && !isBlowout
        )
    }

    /// Evaluates candidates under strict opt-in, 90s manual override grace, 45s dwell lock, score threshold, and margin hysteresis.
    public static func evaluate(
        isEnabled: Bool,
        candidates: [SmartAudioFocusCandidate],
        currentAudioTabID: UUID?,
        lastAutoSwitchAt: Date?,
        lastManualOverrideAt: Date?,
        now: Date = Date()
    ) -> SmartAudioFocusDecision {
        guard isEnabled else {
            return .hold(.disabled)
        }

        let uniqueTabIDs = Set(candidates.map(\.tabID))
        guard candidates.count >= 2, uniqueTabIDs.count >= 2 else {
            return .hold(.insufficientMatchedSlots)
        }

        if let lastManual = lastManualOverrideAt {
            let elapsed = now.timeIntervalSince(lastManual)
            if elapsed >= 0, elapsed < manualOverrideGraceSeconds {
                return .hold(.manualOverrideGrace(remainingSeconds: manualOverrideGraceSeconds - elapsed))
            }
        }

        if let lastAuto = lastAutoSwitchAt {
            let elapsed = now.timeIntervalSince(lastAuto)
            if elapsed >= 0, elapsed < dwellLockSeconds {
                return .hold(.dwellLock(remainingSeconds: dwellLockSeconds - elapsed))
            }
        }

        let scored = candidates.map { candidate in
            (candidate: candidate, excitement: score(game: candidate.game))
        }

        let sorted = scored.sorted { lhs, rhs in
            if lhs.excitement.score != rhs.excitement.score {
                return lhs.excitement.score > rhs.excitement.score
            }
            let lhsFocused = (lhs.candidate.tabID == currentAudioTabID)
            let rhsFocused = (rhs.candidate.tabID == currentAudioTabID)
            if lhsFocused != rhsFocused {
                return lhsFocused
            }
            return lhs.candidate.slotIndex < rhs.candidate.slotIndex
        }

        guard let best = sorted.first else {
            return .hold(.insufficientMatchedSlots)
        }

        guard best.excitement.score >= minimumSwitchScore else {
            return .hold(.belowThreshold(bestScore: best.excitement.score))
        }

        if best.candidate.tabID == currentAudioTabID {
            return .hold(.alreadyFocused)
        }

        let currentScore = currentAudioTabID.flatMap { currentID in
            scored.first(where: { $0.candidate.tabID == currentID })?.excitement.score
        } ?? 0

        guard best.excitement.score >= currentScore + minimumMarginOverCurrent else {
            return .hold(.insufficientMargin(bestScore: best.excitement.score, currentScore: currentScore))
        }

        return .switchTo(
            tabID: best.candidate.tabID,
            slotIndex: best.candidate.slotIndex,
            score: best.excitement,
            previousScore: currentScore
        )
    }

    // MARK: - Helpers

    private static func hasRecentWinProbabilitySwing(in history: [WinProbabilityPoint]) -> Bool {
        guard history.count >= 2 else { return false }
        let recent = history.suffix(5)
        let probs = recent.map(\.homeWinProb)
        guard let minP = probs.min(), let maxP = probs.max() else { return false }
        return (maxP - minP) >= 0.15
    }

    private static func parseClockSeconds(_ rawClock: String?) -> Double? {
        guard let rawClock else { return nil }
        let trimmed = rawClock.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if trimmed.contains(":") {
            let parts = trimmed.split(separator: ":", omittingEmptySubsequences: false)
            if parts.count == 2,
               let mins = Double(parts[0]), mins.isFinite, mins >= 0,
               let secs = Double(parts[1]), secs.isFinite, secs >= 0 {
                return (mins * 60.0) + secs
            }
        }

        let numericPrefix = trimmed.prefix { $0.isNumber || $0 == "." }
        if !numericPrefix.isEmpty, let secs = Double(numericPrefix), secs.isFinite, secs >= 0 {
            return secs
        }
        return nil
    }

    private static func parseSoccerMinute(clock: String?, detail: String) -> Int? {
        for source in [clock, detail].compactMap({ $0 }) {
            let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if let colonIdx = trimmed.firstIndex(of: ":"),
               let mins = Int(trimmed[..<colonIdx].filter(\.isNumber)) {
                return mins
            }
            if let quoteIdx = trimmed.firstIndex(of: "'"),
               let mins = Int(trimmed[..<quoteIdx].filter(\.isNumber)) {
                let extraPart = trimmed[trimmed.index(after: quoteIdx)...]
                let extra = Int(extraPart.filter(\.isNumber)) ?? 0
                return mins + extra
            }
        }
        return nil
    }

    private static func parseF1RemainingLaps(clock: String?, detail: String) -> Int? {
        for source in [detail, clock].compactMap({ $0 }) {
            let tokens = source.split { !$0.isNumber && $0 != "/" }
            for token in tokens where token.contains("/") {
                let parts = token.split(separator: "/")
                if parts.count == 2,
                   let current = Int(parts[0]),
                   let total = Int(parts[1]),
                   total >= current,
                   total > 0 {
                    return total - current
                }
            }
        }
        return nil
    }
}

import Foundation

@main
struct VimKeyCoreTestRunner {
    static var passedCount = 0
    static var failedCount = 0

    static func expect(_ condition: @autoclosure () -> Bool, _ message: String, file: String = #file, line: Int = #line) {
        if !condition() {
            fputs("  ✗ FAIL (\(URL(fileURLWithPath: file).lastPathComponent):\(line)): \(message)\n", stderr)
            failedCount += 1
        }
    }

    static func runTest(_ name: String, _ body: () -> Void) {
        let failuresBefore = failedCount
        body()
        if failedCount == failuresBefore {
            passedCount += 1
            print("  ✓ \(name)")
        } else {
            print("  ✗ \(name)")
        }
    }

    static func main() {
        print("Running VimKeyCore Test Suite...")

        runTest("Typing '6' suggests arrow keys, hjkl, delete/edit operators with dynamic count 6") {
            var engine = VimGrammarEngine()
            engine.process(.char("6"))

            let snap = engine.makeSnapshot()
            expect(snap.mode == .normal, "Expected normal mode")
            expect(snap.sequenceText == "6", "Expected sequence '6'")
            expect(snap.dimNonHighlightedKeys == true, "Expected non-valid keys to dim")

            // Arrow keys & Vim motions
            expect(snap.keyHighlights[.leftArrow] != nil, "Left arrow should be highlighted")
            expect(snap.keyHighlights[.downArrow] != nil, "Down arrow should be highlighted")
            expect(snap.keyHighlights[.upArrow] != nil, "Up arrow should be highlighted")
            expect(snap.keyHighlights[.rightArrow] != nil, "Right arrow should be highlighted")
            expect(snap.keyHighlights[.h] != nil, "'h' should be highlighted")
            expect(snap.keyHighlights[.j] != nil, "'j' should be highlighted")
            expect(snap.keyHighlights[.k] != nil, "'k' should be highlighted")
            expect(snap.keyHighlights[.l] != nil, "'l' should be highlighted")

            // Delete & edit operators
            expect(snap.keyHighlights[.d]?.category == .operatorEdit, "'d' should highlight as operatorEdit")
            expect(snap.keyHighlights[.x]?.category == .operatorEdit, "'x' should highlight as operatorEdit")
            expect(snap.keyHighlights[.delete]?.category == .operatorEdit, "Delete key should highlight as operatorEdit")
            expect(snap.keyHighlights[.c]?.category == .operatorEdit, "'c' should highlight as operatorEdit")
            expect(snap.keyHighlights[.y]?.category == .operatorEdit, "'y' should highlight as operatorEdit")

            // Dynamic interpolation of '6'
            let allDetails = snap.hintGroups.flatMap(\.hints).map(\.detail).joined(separator: " ")
            expect(allDetails.contains("6dd"), "Details should dynamically include '6dd'")
            expect(allDetails.contains("6G"), "Details should dynamically include '6G'")
            expect(allDetails.contains("6↓"), "Details should dynamically include '6↓'")
        }

        runTest("Typing '6d' enters operator-pending delete and '6dd' deletes 6 lines") {
            var engine = VimGrammarEngine()
            engine.process(.char("6"))
            engine.process(.char("d"))

            let pending = engine.makeSnapshot()
            expect(pending.sequenceText == "6d", "Expected sequence '6d'")
            expect(pending.keyHighlights[.d] != nil, "'d' should be highlighted for 6dd")
            expect(pending.keyHighlights[.i]?.category == .textObject, "'i' should be highlighted as textObject")
            expect(pending.keyHighlights[.a]?.category == .textObject, "'a' should be highlighted as textObject")
            expect(pending.keyHighlights[.downArrow]?.category == .motion, "Down arrow should highlight as motion")

            engine.process(.char("d"))
            let done = engine.makeSnapshot()
            expect(done.sequenceText == "", "Sequence should clear after completion")
            expect(done.lastCompleted?.sequence == "6dd", "Last completed should be 6dd")
            expect(done.lastCompleted?.summary.contains("6 行") == true, "Summary should mention 6 行")
        }

        runTest("Text objects di\" and ciw transition modes properly") {
            var engine = VimGrammarEngine()
            engine.process(.char("d"))
            engine.process(.char("i"))

            let snap = engine.makeSnapshot()
            expect(snap.sequenceText == "di", "Expected 'di'")
            expect(snap.keyHighlights[.w]?.category == .textObject, "'w' should highlight as textObject")
            expect(snap.keyHighlights[.quote]?.category == .textObject, "Quote should highlight as textObject")
            expect(snap.keyHighlights[.leftBracket]?.category == .textObject, "Bracket should highlight as textObject")

            engine.process(.char("\""))
            expect(engine.makeSnapshot().mode == .normal, "di\" stays in normal mode")
            expect(engine.makeSnapshot().lastCompleted?.sequence == "di\"", "Last completed should be di\"")

            // ciw enters insert mode
            engine.process(.char("c"))
            engine.process(.char("i"))
            engine.process(.char("w"))
            expect(engine.makeSnapshot().mode == .insert, "ciw should transition to insert mode")
            expect(engine.makeSnapshot().lastCompleted?.sequence == "ciw", "Last completed should be ciw")

            // Esc returns to normal mode
            engine.process(.escape)
            expect(engine.makeSnapshot().mode == .normal, "Esc should return to normal mode")
        }

        runTest("Registers, g-prefix, z-prefix, and Ctrl+W window commands") {
            var engine = VimGrammarEngine()

            // "+yy
            engine.process(.char("\""))
            expect(engine.makeSnapshot().keyHighlights[.equal] != nil, "System clipboard '+' key should highlight")
            engine.process(.char("+"))
            expect(engine.makeSnapshot().keyHighlights[.y] != nil, "'y' should highlight after selecting register")
            engine.process(.char("y"))
            engine.process(.char("y"))
            expect(engine.makeSnapshot().lastCompleted?.sequence == "\"+yy", "Expected \"+yy")

            // 12gg
            engine.process(.char("1"))
            engine.process(.char("2"))
            engine.process(.char("g"))
            engine.process(.char("g"))
            expect(engine.makeSnapshot().lastCompleted?.sequence == "12gg", "Expected 12gg")
            expect(engine.makeSnapshot().lastCompleted?.summary.contains("12") == true, "Expected line 12 summary")

            // zz
            engine.process(.char("z"))
            expect(engine.makeSnapshot().keyHighlights[.z] != nil, "'z' should highlight for zz")
            engine.process(.char("z"))
            expect(engine.makeSnapshot().lastCompleted?.sequence == "zz", "Expected zz")

            // Ctrl+W v
            engine.process(.ctrl("w"))
            expect(engine.makeSnapshot().keyHighlights[.v] != nil, "'v' should highlight after Ctrl+W")
            engine.process(.char("v"))
            expect(engine.makeSnapshot().lastCompleted?.summary.contains("垂直分屏") == true, "Expected vertical split summary")
        }

        runTest("Holding Control reveals Ctrl shortcut overlay") {
            var engine = VimGrammarEngine()
            engine.setHeldModifiers(.control)
            let snap = engine.makeSnapshot()
            expect(snap.phaseBadge.contains("Control"), "Expected Control phase badge")
            expect(snap.keyHighlights[.r]?.requiresControl == true, "Ctrl+R should highlight")
            expect(snap.keyHighlights[.w]?.requiresControl == true, "Ctrl+W should highlight")
            expect(snap.keyHighlights[.d]?.requiresControl == true, "Ctrl+D should highlight")
        }

        runTest("Visual mode motions, text objects, and operators") {
            var engine = VimGrammarEngine()
            engine.process(.char("v"))
            expect(engine.makeSnapshot().mode == .visual, "Expected visual mode")
            engine.process(.char("i"))
            engine.process(.char("w"))
            expect(engine.makeSnapshot().mode == .visual, "Selecting text object keeps visual mode active")
            engine.process(.char("y"))
            expect(engine.makeSnapshot().mode == .normal, "Yank returns to normal mode")
        }

        runTest("Command mode filters Ex commands and completes on Enter") {
            var engine = VimGrammarEngine()
            engine.process(.char(":"))
            engine.process(.char("w"))
            engine.process(.char("q"))
            let typing = engine.makeSnapshot()
            expect(typing.mode == .command, "Expected command mode")
            expect(typing.commandLineText == ":wq", "Expected ':wq'")

            engine.process(.enter)
            let done = engine.makeSnapshot()
            expect(done.mode == .normal, "Enter completes command and returns to normal")
            expect(done.lastCompleted?.sequence == ":wq", "Last completed should be :wq")
        }

        runTest("Insert mode jk/jj fast chord escapes to Normal while normal typing skips snapshot churn") {
            var engine = VimGrammarEngine()
            engine.process(.char("i"))
            expect(engine.makeSnapshot().mode == .insert, "Expected insert mode")

            let t0 = Date(timeIntervalSince1970: 1000)
            let changedA = engine.process(.char("h"), now: t0)
            expect(changedA == false, "Plain insert typing should report no grammar state change")

            // Slow j -> k (> 0.35s) should stay in Insert mode
            let changedJ1 = engine.process(.char("j"), now: t0.addingTimeInterval(1.0))
            let changedK1 = engine.process(.char("k"), now: t0.addingTimeInterval(2.0))
            expect(changedJ1 == false && changedK1 == false, "Slow j...k should stay in insert mode")
            expect(engine.makeSnapshot().mode == .insert, "Should remain in insert mode after slow j...k")

            // Fast j -> k (< 0.35s) should escape to Normal mode!
            _ = engine.process(.char("j"), now: t0.addingTimeInterval(3.0))
            let escaped = engine.process(.char("k"), now: t0.addingTimeInterval(3.12))
            expect(escaped == true, "Fast jk chord should trigger state change")
            expect(engine.makeSnapshot().mode == .normal, "Fast jk should return to normal mode")
            expect(engine.makeSnapshot().lastCompleted?.sequence == "jk", "Should record jk completion")
        }

        runTest("GrammarSnapshot precomputes sequencePhysicalKeys for O(1) keyboard lookup") {
            var engine = VimGrammarEngine()
            engine.process(.char("6"))
            engine.process(.char("d"))
            let snap = engine.makeSnapshot()
            expect(snap.sequencePhysicalKeys.contains(.digit6), "Should contain digit6")
            expect(snap.sequencePhysicalKeys.contains(.d), "Should contain d")
            expect(snap.sequencePhysicalKeys.count == 2, "Should contain exactly 2 sequence keys")
        }

        runTest("MacBook ANSI keyboard rows strictly sum to 14.5 units") {
            for (idx, row) in MacBookKeyboardLayout.mainRows.enumerated() {
                let sum = row.reduce(0.0) { $0 + $1.widthUnits }
                expect(abs(sum - MacBookKeyboardLayout.totalUnits) < 0.0001, "Row \(idx + 1) sum \(sum) != 14.5")
            }
            let bottomLeftSum = MacBookKeyboardLayout.bottomLeftKeys.reduce(0.0) { $0 + $1.widthUnits }
            expect(abs((bottomLeftSum + 3.0) - MacBookKeyboardLayout.totalUnits) < 0.0001, "Bottom row sum != 14.5")
        }

        print("\nResults: \(passedCount) passed, \(failedCount) failed.")
        if failedCount > 0 {
            exit(1)
        }
    }
}

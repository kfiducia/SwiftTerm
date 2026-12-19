#if os(iOS)
import Testing
import UIKit
@testable import SwiftTerm

/// The keyboard applies a pending autocorrection when told the text is about to change.
/// A reset means the line already changed, so that correction must not reach the program.
@Suite(.serialized)
@MainActor
struct IOSResetInputBufferTests {
    private final class Delegate: TerminalViewDelegate {
        var writes: [[UInt8]] = []
        func send(source: TerminalView, data: ArraySlice<UInt8>) { writes.append(Array(data)) }
        func sizeChanged(source: TerminalView, newCols: Int, newRows: Int) {}
        func setTerminalTitle(source: TerminalView, title: String) {}
        func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
        func scrolled(source: TerminalView, position: Double) {}
        func rangeChanged(source: TerminalView, startY: Int, endY: Int) {}
        func requestOpenLink(source: TerminalView, link: String, params: [String: String]) {}
    }

    /// A keyboard that corrects the whole buffer the first time it hears of a change.
    private final class CorrectingKeyboard: NSObject, UITextInputDelegate {
        weak var view: TerminalView?
        var correction: String?

        private func correct() {
            guard let view, let text = correction,
                  let range = view.textRange(from: view.beginningOfDocument, to: view.endOfDocument)
            else { return }
            correction = nil
            view.replace(range, withText: text)
        }

        func selectionWillChange(_ textInput: UITextInput?) { correct() }
        func selectionDidChange(_ textInput: UITextInput?) {}
        func textWillChange(_ textInput: UITextInput?) { correct() }
        func textDidChange(_ textInput: UITextInput?) {}
        @available(iOS 18.4, *)
        func conversationContext(_ context: UIConversationContext?, didChange textInput: UITextInput?) {}
    }

    private func fixture() -> (TerminalView, Delegate, CorrectingKeyboard) {
        let view = TerminalView(frame: CGRect(x: 0, y: 0, width: 320, height: 160))
        let delegate = Delegate()
        view.terminalDelegate = delegate
        let keyboard = CorrectingKeyboard()
        keyboard.view = view
        view.inputDelegate = keyboard
        view.insertText("teh")
        delegate.writes = []
        return (view, delegate, keyboard)
    }

    @Test func aCorrectionAppliedDuringAResetSendsNothing() {
        let (view, delegate, keyboard) = fixture()
        keyboard.correction = "the"

        view.resetInputBuffer()

        #expect(keyboard.correction == nil)
        #expect(delegate.writes.isEmpty)
        #expect(view.textInputStorage.isEmpty)
    }

    @Test func aCorrectionAfterAResetStillReplaces() {
        let (view, delegate, keyboard) = fixture()
        view.resetInputBuffer()
        view.insertText("teh")
        delegate.writes = []

        keyboard.correction = "the"
        keyboard.textWillChange(view)

        #expect(delegate.writes.flatMap { $0 } == [0x7f, 0x7f, 0x7f] + Array("the".utf8))
    }
}
#endif

//
//  Speaker.swift
//  Kairos
//
//  Says text aloud with the Mac's own speech engine: no network, no API key.
//  Uses the default US English voice, which is the System voice chosen under
//  System Settings, Accessibility, Spoken Content.
//

import AVFoundation

final class Speaker {

    private let synthesizer = AVSpeechSynthesizer()

    /// Says `text` once, cutting off anything still being said. Does nothing for
    /// blank text.
    func speak(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        stop()

        // A closing period keeps some voices from clipping the last sound.
        // Only the spoken string gets it; the chat text is untouched.
        let spoken = text.last?.isPunctuation == true ? text : text + "."
        let utterance = AVSpeechUtterance(string: spoken)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        synthesizer.speak(utterance)
    }

    /// Stops speaking immediately.
    func stop() {
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
    }
}

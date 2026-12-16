#if !TIENDA
import AVFoundation

/// Grabadora de audio a 16 kHz, mono, float32.
/// Usa AVAudioSession (.playAndRecord + .mixWithOthers) y AVAudioEngine + AVAudioConverter.
@MainActor
final class Grabadora {
    private let alRecibir: @Sendable ([Float]) -> Void
    private var engine: AVAudioEngine?
    private(set) var capturando = false

    init(alRecibir: @escaping @Sendable ([Float]) -> Void) {
        self.alRecibir = alRecibir
    }

    /// Enciende el micrófono. Lanza si no se puede configurar la sesión de audio.
    func encender() throws {
        let sesion = AVAudioSession.sharedInstance()
        try sesion.setCategory(.playAndRecord, options: .mixWithOthers)
        try sesion.setActive(true)

        let engine = AVAudioEngine()
        let nodoEntrada = engine.inputNode
        let formatoEntrada = nodoEntrada.outputFormat(forBus: 0)

        // Formato de salida: 16 kHz, mono, float32
        guard let formatoSalida = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 16000,
            channels: 1,
            interleaved: false
        ) else {
            throw GrabadoraError.formatoNoDisponible
        }

        guard let conversor = AVAudioConverter(from: formatoEntrada, to: formatoSalida) else {
            throw GrabadoraError.formatoNoDisponible
        }

        let callback = alRecibir
        // shortcut: tamaño del buffer de salida fijo a 1600 muestras (100 ms a 16 kHz),
        // suficiente para dictado; si el buffer de entrada tiene más frames, se hacen varias pasadas.
        nodoEntrada.installTap(onBus: 0, bufferSize: 4096, format: formatoEntrada) {
            [weak self] buffer, _ in
            guard let self, self.capturando else { return }

            let frameCount = AVAudioFrameCount(1600)
            guard let bufferSalida = AVAudioPCMBuffer(
                pcmFormat: formatoSalida,
                frameCapacity: frameCount
            ) else { return }

            var error: NSError?
            conversor.convert(to: bufferSalida, error: &error) { _, outStatus in
                outStatus.pointee = .haveData
                return buffer
            }

            guard error == nil,
                  bufferSalida.frameLength > 0,
                  let datos = bufferSalida.floatChannelData?[0] else { return }

            let muestras = Array(UnsafeBufferPointer(
                start: datos,
                count: Int(bufferSalida.frameLength)
            ))
            callback(muestras)
        }

        try engine.start()
        self.engine = engine
        capturando = true
    }

    func apagar() {
        capturando = false
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

private enum GrabadoraError: Error {
    case formatoNoDisponible
}
#endif

#if !TIENDA
import AVFoundation

/// Grabadora de audio a 16 kHz, mono, float32.
/// `alRecibir` llega en orden y en el hilo principal.
@MainActor
final class Grabadora {
    private let alRecibir: @MainActor ([Float]) -> Void
    private var engine: AVAudioEngine?

    init(alRecibir: @escaping @MainActor ([Float]) -> Void) {
        self.alRecibir = alRecibir
    }

    /// Enciende el micrófono. Lanza si no se puede configurar la sesión de audio.
    func encender() throws {
        let sesion = AVAudioSession.sharedInstance()
        try sesion.setCategory(.playAndRecord, options: .mixWithOthers)
        try sesion.setActive(true)

        let engine = AVAudioEngine()
        let entrada = engine.inputNode
        let formato = entrada.outputFormat(forBus: 0)
        guard formato.sampleRate > 0, let conversor = Conversor16k(desde: formato) else {
            throw GrabadoraError.formatoNoDisponible
        }
        entrada.installTap(
            onBus: 0, bufferSize: 4096, format: formato,
            block: Self.bloque(conversor: conversor, alRecibir: alRecibir)
        )
        try engine.start()
        self.engine = engine
    }

    /// El bloque corre en el hilo de audio: si se escribiera dentro de un método de esta
    /// clase heredaría el hilo principal y Swift 6 cerraría la app al llegar el primer sonido.
    private nonisolated static func bloque(
        conversor: Conversor16k,
        alRecibir: @escaping @MainActor ([Float]) -> Void
    ) -> AVAudioNodeTapBlock {
        { buffer, _ in
            let muestras = conversor.convertir(buffer)
            guard !muestras.isEmpty else { return }
            // La cola principal conserva el orden; un `Task` por trozo, no.
            DispatchQueue.main.async { alRecibir(muestras) }
        }
    }

    var enMarcha: Bool { engine?.isRunning == true }

    /// Vuelve a encender sin soltar la sesión: en segundo plano iOS no dejaría recuperarla.
    func reiniciar() throws {
        parar()
        try encender()
    }

    private func parar() {
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
    }

    func apagar() {
        parar()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

/// Pasa buffers del micrófono a 16 kHz mono float32. Solo lo usa el hilo de audio.
final class Conversor16k {
    private let conversor: AVAudioConverter
    private let salida: AVAudioFormat

    init?(desde entrada: AVAudioFormat) {
        guard let salida = AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false
        ), let conversor = AVAudioConverter(from: entrada, to: salida) else { return nil }
        self.salida = salida
        self.conversor = conversor
    }

    func convertir(_ buffer: AVAudioPCMBuffer) -> [Float] {
        let proporcion = salida.sampleRate / buffer.format.sampleRate
        let capacidad = AVAudioFrameCount((Double(buffer.frameLength) * proporcion).rounded(.up)) + 32
        guard let destino = AVAudioPCMBuffer(pcmFormat: salida, frameCapacity: capacidad) else { return [] }

        // Cada buffer se entrega una sola vez: repetirlo duplicaría la voz.
        nonisolated(unsafe) var pendiente: AVAudioPCMBuffer? = buffer
        var error: NSError?
        conversor.convert(to: destino, error: &error) { _, estado in
            guard let entrega = pendiente else {
                estado.pointee = .noDataNow
                return nil
            }
            pendiente = nil
            estado.pointee = .haveData
            return entrega
        }
        guard error == nil, destino.frameLength > 0, let datos = destino.floatChannelData?[0] else { return [] }
        return Array(UnsafeBufferPointer(start: datos, count: Int(destino.frameLength)))
    }
}

private enum GrabadoraError: Error {
    case formatoNoDisponible
}
#endif

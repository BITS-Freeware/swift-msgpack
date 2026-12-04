import Foundation

/// Decodes MessagePack values from a stream of byte chunks.
///
/// Feed chunks as they arrive with `feed(_:)`, then pull values out with
/// `decodeNext()`. A value may span several chunks: `decodeNext()` returns
/// `nil` while the next value is not yet complete, so the caller can feed
/// more and try again. Once `endOfStream()` has been called, an incomplete
/// value is a real `truncated` error rather than a "need more data" signal.
///
/// The decoder enforces `Limits`. The input-size limit is checked as bytes
/// are fed, so a stream larger than `maxInputSize` is rejected before any
/// value is decoded.
public final class StreamingDecoder: @unchecked Sendable {
    private let core: DecoderCore
    private let limits: Limits
    private let registry: ExtensionRegistry?
    private var finished = false
    private var totalFed = 0

    /// Create a streaming decoder with the given limits.
    public init(limits: Limits = .default) {
        self.limits = limits
        self.registry = nil
        self.core = DecoderCore([], limits: limits)
    }

    /// Create a streaming decoder with the given limits and an extension
    /// registry.
    public init(limits: Limits = .default, registry: ExtensionRegistry) {
        self.limits = limits
        self.registry = registry
        self.core = DecoderCore([], limits: limits, registry: registry)
    }

    /// Feed a chunk of bytes.
    ///
    /// - Throws: `MessagePackError.inputTooLarge` if the total number of
    ///   bytes fed so far exceeds `maxInputSize`.
    public func feed(_ chunk: [UInt8]) throws {
        totalFed += chunk.count
        if totalFed > limits.maxInputSize {
            throw MessagePackError.inputTooLarge(offset: totalFed)
        }
        core.append(chunk)
    }

    /// Feed a chunk of bytes.
    public func feed(_ chunk: Data) throws {
        try feed([UInt8](chunk))
    }

    /// Mark the end of the stream.
    ///
    /// After this, `decodeNext()` treats an incomplete value as a `truncated`
    /// error instead of returning `nil`.
    public func endOfStream() {
        finished = true
    }

    /// Whether `endOfStream()` has been called.
    public var isFinished: Bool { finished }

    /// The number of bytes fed so far.
    public var bytesFed: Int { totalFed }

    /// Decode the next complete value.
    ///
    /// Returns the value if it is fully present, or `nil` if more data is
    /// needed (the stream is not finished). Throws a real error if the value
    /// is malformed, or if the stream is finished and the value is incomplete.
    public func decodeNext() throws -> Value? {
        if core.isAtEnd {
            if finished {
                throw MessagePackError.truncated(offset: core.consumed)
            }
            return nil
        }
        let start = core.consumed
        do {
            return try core.decodeNext()
        } catch MessagePackError.truncated {
            // The value is not complete yet. Rewind to its start so the next
            // call retries the whole value once more data has been fed.
            core.rewind(to: start)
            if finished {
                throw MessagePackError.truncated(offset: start)
            }
            return nil
        }
    }

    /// Decode the next value as an extension of the given type.
    ///
    /// Behaves like `decodeNext()` but requires the value to be an extension
    /// of `type` with a registered handler.
    public func decodeExtension<T: Sendable>(_ type: Int8) throws -> T? {
        guard let v = try decodeNext() else {
            return nil
        }
        guard case .ext(let t, let data) = v, t == type else {
            throw MessagePackError.unknownExtType(type)
        }
        guard let registry,
              let result: T = try registry.decode(type, payload: data) else {
            throw MessagePackError.unknownExtType(type)
        }
        return result
    }
}

// Apple's compression_stream for the one algorithm CraCore asks of it, raw DEFLATE: a shared boost's or easel's link is
// unpacked a piece at a time, so a link made to unpack into gigabytes stops at the limit.

public struct compression_status: Equatable, Sendable { public let rawValue: Int32 }
public let COMPRESSION_STATUS_OK = compression_status(rawValue: 0)
public let COMPRESSION_STATUS_ERROR = compression_status(rawValue: -1)
public let COMPRESSION_STATUS_END = compression_status(rawValue: 1)

public struct compression_stream_operation: Equatable, Sendable { public let rawValue: UInt32 }
public let COMPRESSION_STREAM_ENCODE = compression_stream_operation(rawValue: 0)
public let COMPRESSION_STREAM_DECODE = compression_stream_operation(rawValue: 1)

public struct compression_stream_flags: Equatable, Sendable { public let rawValue: UInt32 }
public let COMPRESSION_STREAM_FINALIZE = compression_stream_flags(rawValue: 1)

public let COMPRESSION_ZLIB = compression_algorithm(raw: 0x205)

public struct compression_stream {
    public var dst_ptr: UnsafeMutablePointer<UInt8>
    public var dst_size: Int
    public var src_ptr: UnsafePointer<UInt8>
    public var src_size: Int
    public var state: UnsafeMutableRawPointer?
    public init(dst_ptr: UnsafeMutablePointer<UInt8>, dst_size: Int, src_ptr: UnsafePointer<UInt8>, src_size: Int, state: UnsafeMutableRawPointer?) {
        (self.dst_ptr, self.dst_size, self.src_ptr, self.src_size, self.state) = (dst_ptr, dst_size, src_ptr, src_size, state)
    }
}

private final class StreamState {
    let encodes: Bool
    var encoder = Deflater.Encoder(), closed = false
    var inflater: Inflater?
    /// How much of what was made the caller has.
    var given = 0
    init(encodes: Bool) { self.encodes = encodes }

    func give(_ made: [UInt8], to stream: inout compression_stream) {
        let n = min(stream.dst_size, made.count - given)
        guard n > 0 else { return }
        made.withUnsafeBufferPointer { stream.dst_ptr.update(from: $0.baseAddress! + given, count: n) }
        stream.dst_ptr += n
        stream.dst_size -= n
        given += n
    }
}

public func compression_stream_init(_ stream: UnsafeMutablePointer<compression_stream>, _ operation: compression_stream_operation,
                                    _ algorithm: compression_algorithm) -> compression_status {
    guard algorithm.raw == COMPRESSION_ZLIB.raw else { return COMPRESSION_STATUS_ERROR }
    stream.pointee.state = Unmanaged.passRetained(StreamState(encodes: operation == COMPRESSION_STREAM_ENCODE)).toOpaque()
    return COMPRESSION_STATUS_OK
}

@discardableResult
public func compression_stream_destroy(_ stream: UnsafeMutablePointer<compression_stream>) -> compression_status {
    guard let state = stream.pointee.state else { return COMPRESSION_STATUS_ERROR }
    Unmanaged<StreamState>.fromOpaque(state).release()
    stream.pointee.state = nil
    return COMPRESSION_STATUS_OK
}

/// Unpacking wants the whole of what is packed from the first call on, with COMPRESSION_STREAM_FINALIZE.
public func compression_stream_process(_ stream: UnsafeMutablePointer<compression_stream>, _ flags: Int32) -> compression_status {
    guard let held = stream.pointee.state else { return COMPRESSION_STATUS_ERROR }
    let state = Unmanaged<StreamState>.fromOpaque(held).takeUnretainedValue(), last = flags & Int32(COMPRESSION_STREAM_FINALIZE.rawValue) != 0
    let source = UnsafeBufferPointer(start: stream.pointee.src_ptr, count: stream.pointee.src_size)
    if state.encodes {
        if !state.closed, last || !source.isEmpty {
            // What the caller has already goes.
            state.encoder.drop(state.given)
            state.given = 0
            state.encoder.write(Array(source), last: last)
            state.closed = last
            stream.pointee.src_ptr += source.count
            stream.pointee.src_size = 0
        }
        state.give(state.encoder.bits.out, to: &stream.pointee)
        return state.closed && state.given == state.encoder.bits.out.count ? COMPRESSION_STATUS_END : COMPRESSION_STATUS_OK
    }
    var inflater = state.inflater ?? Inflater(src: Array(source))
    guard last, source.count == inflater.src.count - inflater.pos else { return COMPRESSION_STATUS_ERROR }
    state.inflater = nil // or its bytes would be copied at each call
    let before = inflater.pos
    defer { state.inflater = inflater }
    do { try inflater.read(until: state.given + stream.pointee.dst_size) } catch { return COMPRESSION_STATUS_ERROR }
    stream.pointee.src_ptr += inflater.pos - before
    stream.pointee.src_size -= inflater.pos - before
    state.give(inflater.out, to: &stream.pointee)
    return inflater.ended && state.given == inflater.out.count ? COMPRESSION_STATUS_END : COMPRESSION_STATUS_OK
}

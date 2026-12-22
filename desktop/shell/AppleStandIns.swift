import Foundation
import CraCore

// What the shared app files call that only the Mac has, under the same names, so those files stay as they are.

#if !canImport(Darwin)
let CLOCK_UPTIME_RAW: Int32 = 8

/// Nanoseconds since start-up, time asleep left out.
func clock_gettime_nsec_np(_ clock: Int32) -> UInt64 { DispatchTime.now().uptimeNanoseconds }
#endif

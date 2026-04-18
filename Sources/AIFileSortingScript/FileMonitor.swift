import Foundation
import CoreServices

class FileMonitor {
    private var stream: FSEventStreamRef?
    private let callback: (URL) -> Void
    
    init(paths: [String], callback: @escaping (URL) -> Void) {
        self.callback = callback
        
        let pathsToWatch = paths.map { NSString(string: $0).expandingTildeInPath } as CFArray
        var context = FSEventStreamContext(version: 0, info: UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque()), retain: nil, release: nil, copyDescription: nil)
        
        let eventCallback: FSEventStreamCallback = { (
            streamRef,
            clientCallBackInfo,
            numEvents,
            eventPaths,
            eventFlags,
            eventIds
        ) in
            let monitor = Unmanaged<FileMonitor>.fromOpaque(clientCallBackInfo!).takeUnretainedValue()
            let paths = Unmanaged<CFArray>.fromOpaque(eventPaths).takeUnretainedValue() as! [String]
            
            for i in 0..<numEvents {
                let path = paths[i]
                let flags = eventFlags[i]
                
                // We are interested in file creations or moves into the directory
                // FSEvents flags can be complex, but usually ItemCreated or ItemRenamed (for moves) are key
                if (flags & UInt32(kFSEventStreamEventFlagItemCreated) != 0) ||
                   (flags & UInt32(kFSEventStreamEventFlagItemRenamed) != 0) {
                    monitor.callback(URL(fileURLWithPath: path))
                }
            }
        }
        
        let timeDelay: TimeInterval = 1.0 // Latency in seconds
        
        self.stream = FSEventStreamCreate(
            kCFAllocatorDefault,
            eventCallback,
            &context,
            pathsToWatch,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            timeDelay,
            UInt32(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagNoDefer)
        )
    }
    
    func start() {
        guard let stream = stream else { return }
        FSEventStreamScheduleWithRunLoop(stream, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)
        FSEventStreamStart(stream)
    }
    
    func stop() {
        guard let stream = stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }
}

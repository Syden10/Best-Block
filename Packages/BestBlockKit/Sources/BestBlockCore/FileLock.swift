import Foundation

/// An exclusive `flock` on a file in the shared container, so the app and its extensions (separate
/// processes) take turns. Not reentrant: never take the same lock again inside `body`.
enum FileLock {
    /// Holds the lock while `body` runs, blocking the thread until it's free. For short work only.
    static func withLock<T>(_ url: URL, _ body: () -> T) -> T {
        guard let fd = open(url) else { return body() } // no container (tests): nothing to coordinate with
        defer { close(fd) }
        while flock(fd, LOCK_EX) != 0, errno == EINTR {}
        defer { flock(fd, LOCK_UN) }
        return body()
    }

    /// Holds the lock across `body`'s suspensions. Waits by polling, so no thread is blocked while
    /// another process has it. After `timeout` it runs anyway: a crashed holder releases its lock,
    /// so this only happens if one hangs, and stale rules are better than none.
    static func withLock<T>(_ url: URL, timeout: Duration = .seconds(30), _ body: () async -> T) async -> T {
        guard let fd = open(url) else { return await body() }
        defer { close(fd) }
        let deadline = ContinuousClock.now + timeout
        var locked = flock(fd, LOCK_EX | LOCK_NB) == 0
        while !locked, ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(20))
            locked = flock(fd, LOCK_EX | LOCK_NB) == 0
        }
        defer { if locked { flock(fd, LOCK_UN) } }
        return await body()
    }

    private static func open(_ url: URL) -> Int32? {
        let fd = Darwin.open(url.path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        return fd >= 0 ? fd : nil
    }
}

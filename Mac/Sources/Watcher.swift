import Foundation
import HandOverCore

/// Wakes the scan when something happens in the inbox: file presenter (local folder changes), metadata query
/// (iCloud changes), and a slow timer as the safety net.
final class InboxWatcher: NSObject, NSFilePresenter {
    let presentedItemURL: URL?
    let presentedItemOperationQueue = OperationQueue()
    private let onChange: () -> Void
    private var query: NSMetadataQuery?
    private var timer: Timer?

    init(inbox: URL, iCloud: Bool, onChange: @escaping () -> Void) {
        presentedItemURL = inbox
        self.onChange = onChange
        super.init()
        presentedItemOperationQueue.maxConcurrentOperationCount = 1
        NSFileCoordinator.addFilePresenter(self)
        if iCloud {
            let q = NSMetadataQuery()
            q.searchScopes = [NSMetadataQueryUbiquitousDocumentsScope]
            q.predicate = NSPredicate(format: "%K LIKE %@", NSMetadataItemFSNameKey, "*")
            for n in [NSNotification.Name.NSMetadataQueryDidFinishGathering, .NSMetadataQueryDidUpdate] {
                NotificationCenter.default.addObserver(forName: n, object: q, queue: .main) { [weak self] _ in self?.onChange() }
            }
            q.start()
            query = q
        }
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.onChange() }
    }

    func stop() {
        NSFileCoordinator.removeFilePresenter(self)
        query?.stop(); timer?.invalidate()
    }

    func presentedItemDidChange() { onChange() }
    func presentedSubitemDidAppear(at url: URL) { onChange() }
    func presentedSubitemDidChange(at url: URL) { onChange() }
}

import Flutter
import UIKit
import Foundation

public class FlowFileDownloaderPlugin: NSObject, FlutterPlugin, FlutterStreamHandler, URLSessionDownloadDelegate {

    private let methodChannelName = "flow_file_downloader/methods"
    private let eventChannelName = "flow_file_downloader/events"

    private var eventSink: FlutterEventSink?
    private var session: URLSession!

    private var tasks: [String: DownloadTask] = [:]
    private var downloadTasks: [Int: String] = [:]
    private var resumeData: [String: Data] = [:]

    private var downloadQueue: [String] = []
    private var isDownloading = false

    private let lock = NSRecursiveLock()

    private struct DownloadTask {
        let id: String
        let fileName: String
        let url: String
        let filePath: String
        let headers: [String: String]
        let overwrite: Bool

        var downloadedBytes: Int64 = 0
        var totalBytes: Int64 = 0
        var speed: Double = 0
        var remainingTime: Int64? = nil

        var status: String = "queued"
        var error: String? = nil

        var createdAt: Int64 = Int64(Date().timeIntervalSince1970 * 1000)

        var toMap: [String: Any] {
            return [
                "id": id,
                "fileName": fileName,
                "url": url,
                "filePath": filePath,
                "downloadedBytes": downloadedBytes,
                "totalBytes": totalBytes,
                "speed": speed,
                "remainingTime": remainingTime as Any? ?? NSNull(),
                "status": status,
                "error": error as Any? ?? NSNull(),
                "createdAt": createdAt
            ]
        }
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = FlowFileDownloaderPlugin()

        let methodChannel = FlutterMethodChannel(
            name: "flow_file_downloader/methods",
            binaryMessenger: registrar.messenger()
        )

        let eventChannel = FlutterEventChannel(
            name: "flow_file_downloader/events",
            binaryMessenger: registrar.messenger()
        )

        registrar.addMethodCallDelegate(instance, channel: methodChannel)
        eventChannel.setStreamHandler(instance)

        instance.initializeSession()
    }

    private func initializeSession() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 60 * 60 * 24

        session = URLSession(
            configuration: configuration,
            delegate: self,
            delegateQueue: nil
        )
    }

    // MARK: - Event Channel

    public func onListen(
        withArguments arguments: Any?,
        eventSink events: @escaping FlutterEventSink
    ) -> FlutterError? {
        eventSink = events
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        eventSink = nil
        return nil
    }

    private func emit(_ task: DownloadTask) {
        DispatchQueue.main.async {
            self.eventSink?(["task": task.toMap])
        }
    }

    // MARK: - Method Channel

    public func handle(
        _ call: FlutterMethodCall,
        result: @escaping FlutterResult
    ) {
        let args = call.arguments as? [String: Any] ?? [:]

        switch call.method {

        case "initialize":
            result(nil)

        case "download":
            do {
                try download(args)
                result(nil)
            } catch {
                result(
                    FlutterError(
                        code: "DOWNLOAD_ERROR",
                        message: error.localizedDescription,
                        details: nil
                    )
                )
            }

        case "pause":
            pause(args["id"] as? String ?? "")
            result(nil)

        case "resume":
            resume(args["id"] as? String ?? "")
            result(nil)

        case "cancel":
            cancel(args["id"] as? String ?? "")
            result(nil)

        case "cancelAll":
            cancelAll()
            result(nil)

        case "retry":
            retry(args["id"] as? String ?? "")
            result(nil)

        case "getDownloads":
            result(getDownloads())

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - Download

    private func download(_ args: [String: Any]) throws {
        let id = args["id"] as? String ?? UUID().uuidString
        let fileName = args["fileName"] as? String ?? ""
        let urlString = args["url"] as? String ?? ""
        let directory = args["directory"] as? String
        let headers = args["headers"] as? [String: String] ?? [:]
        let overwrite = args["overwrite"] as? Bool ?? false

        guard !fileName.isEmpty,
              fileName != ".",
              fileName != "..",
              !fileName.contains("/"),
              !fileName.contains("\\") else {
            throw NSError(
                domain: "FlowFileDownloader",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Invalid file name"]
            )
        }

        guard let url = URL(string: urlString),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            throw NSError(
                domain: "FlowFileDownloader",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Only HTTP and HTTPS URLs are supported"]
            )
        }

        let targetDirectory = try getDownloadDirectory(directory)
        let fileURL = targetDirectory.appendingPathComponent(fileName)

        lock.lock()
        defer { lock.unlock() }

        guard tasks[id] == nil else {
            throw NSError(
                domain: "FlowFileDownloader",
                code: 3,
                userInfo: [NSLocalizedDescriptionKey: "Duplicate download ID"]
            )
        }

        if FileManager.default.fileExists(atPath: fileURL.path) {
            guard overwrite else {
                throw NSError(
                    domain: "FlowFileDownloader",
                    code: 4,
                    userInfo: [NSLocalizedDescriptionKey: "File already exists: \(fileName)"]
                )
            }

            try FileManager.default.removeItem(at: fileURL)
        }

        let task = DownloadTask(
            id: id,
            fileName: fileName,
            url: urlString,
            filePath: fileURL.path,
            headers: headers,
            overwrite: overwrite
        )

        tasks[id] = task
        downloadQueue.append(id)

        emit(task)
        processQueue()
    }

    private func getDownloadDirectory(_ directory: String?) throws -> URL {
        let fileManager = FileManager.default

        let documentsDirectory = fileManager.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]

        let targetDirectory: URL

        if let directory = directory, !directory.isEmpty {
            let customURL = URL(fileURLWithPath: directory).standardizedFileURL
            let root = documentsDirectory.standardizedFileURL.path

            guard customURL.path == root ||
                  customURL.path.hasPrefix(root + "/") else {
                throw NSError(
                    domain: "FlowFileDownloader",
                    code: 5,
                    userInfo: [
                        NSLocalizedDescriptionKey:
                            "Custom directory must be inside the app Documents directory"
                    ]
                )
            }

            targetDirectory = customURL
        } else {
            targetDirectory = documentsDirectory.appendingPathComponent(
                "Downloads",
                isDirectory: true
            )
        }

        try fileManager.createDirectory(
            at: targetDirectory,
            withIntermediateDirectories: true
        )

        return targetDirectory
    }

    // MARK: - Queue

    private func processQueue() {
        lock.lock()
        defer { lock.unlock() }

        guard !isDownloading else { return }

        while !downloadQueue.isEmpty {
            let id = downloadQueue.removeFirst()

            guard var task = tasks[id],
                  task.status == "queued" else {
                continue
            }

            isDownloading = true
            task.status = "downloading"
            task.error = nil

            tasks[id] = task
            emit(task)

            startDownload(task)
            return
        }
    }

    private func startDownload(_ task: DownloadTask) {
        guard let url = URL(string: task.url) else {
            failTask(task.id, message: "Invalid URL")
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        for (key, value) in task.headers {
            request.setValue(value, forHTTPHeaderField: key)
        }

        let downloadTask: URLSessionDownloadTask

        if let data = resumeData[task.id] {
            downloadTask = session.downloadTask(withResumeData: data)
            resumeData.removeValue(forKey: task.id)
        } else {
            downloadTask = session.downloadTask(with: request)
        }

        downloadTasks[downloadTask.taskIdentifier] = task.id
        downloadTask.resume()
    }

    // MARK: - Pause

    private func pause(_ id: String) {
        lock.lock()
        defer { lock.unlock() }

        guard var task = tasks[id],
              task.status == "queued" ||
              task.status == "downloading" else {
            return
        }

        if task.status == "queued" {
            downloadQueue.removeAll { $0 == id }
            task.status = "paused"
            tasks[id] = task
            emit(task)
            return
        }

        guard let activeTask = findDownloadTask(id: id) else {
            return
        }

        activeTask.cancel { data in
            self.lock.lock()
            defer { self.lock.unlock() }

            if let data = data {
                self.resumeData[id] = data
            }

            if var current = self.tasks[id] {
                current.status = "paused"
                current.speed = 0
                current.remainingTime = nil
                self.tasks[id] = current
                self.emit(current)
            }

            self.isDownloading = false
            self.processQueue()
        }
    }

    // MARK: - Resume

    private func resume(_ id: String) {
        lock.lock()
        defer { lock.unlock() }

        guard var task = tasks[id],
              task.status == "paused" else {
            return
        }

        task.status = "queued"
        task.error = nil

        tasks[id] = task
        downloadQueue.append(id)

        emit(task)
        processQueue()
    }

    // MARK: - Cancel

    private func cancel(_ id: String) {
        lock.lock()
        defer { lock.unlock() }

        guard var task = tasks[id],
              task.status != "completed",
              task.status != "cancelled" else {
            return
        }

        downloadQueue.removeAll { $0 == id }
        resumeData.removeValue(forKey: id)

        if let activeTask = findDownloadTask(id: id) {
            activeTask.cancel()
        }

        try? FileManager.default.removeItem(
            atPath: task.filePath
        )

        task.status = "cancelled"
        task.downloadedBytes = 0
        task.speed = 0
        task.remainingTime = nil

        tasks[id] = task
        emit(task)

        if isDownloading {
            isDownloading = false
            processQueue()
        }
    }

    private func cancelAll() {
        let ids = Array(tasks.keys)

        for id in ids {
            cancel(id)
        }
    }

    // MARK: - Retry

    private func retry(_ id: String) {
        lock.lock()
        defer { lock.unlock() }

        guard var task = tasks[id],
              task.status == "failed" ||
              task.status == "cancelled" else {
            return
        }

        resumeData.removeValue(forKey: id)

        task.status = "queued"
        task.error = nil
        task.downloadedBytes = 0
        task.speed = 0
        task.remainingTime = nil

        try? FileManager.default.removeItem(
            atPath: task.filePath
        )

        tasks[id] = task
        downloadQueue.append(id)

        emit(task)
        processQueue()
    }

    // MARK: - Get Downloads

    private func getDownloads() -> [[String: Any]] {
        lock.lock()
        defer { lock.unlock() }

        return tasks.values.map { $0.toMap }
    }

    private func findDownloadTask(id: String) -> URLSessionDownloadTask? {
        let semaphore = DispatchSemaphore(value: 0)
        var foundTask: URLSessionDownloadTask?
    
        session.getTasksWithCompletionHandler { _, _, downloadTasks in
            foundTask = downloadTasks.first {
                self.downloadTasks[$0.taskIdentifier] == id
            }
            semaphore.signal()
        }
    
        semaphore.wait()
        return foundTask
    }

    private func failTask(_ id: String, message: String) {
        lock.lock()
        defer { lock.unlock() }

        guard var task = tasks[id] else { return }

        task.status = "failed"
        task.error = message
        task.speed = 0
        task.remainingTime = nil

        tasks[id] = task
        emit(task)

        isDownloading = false
        processQueue()
    }

    // MARK: - URLSession Delegate

    public func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard let id = downloadTasks[downloadTask.taskIdentifier] else {
            return
        }

        lock.lock()
        defer { lock.unlock() }

        guard var task = tasks[id],
              task.status == "downloading" else {
            return
        }

        task.downloadedBytes = totalBytesWritten
        task.totalBytes = totalBytesExpectedToWrite

        task.speed = Double(bytesWritten) * 4

        if task.speed > 0 && task.totalBytes > 0 {
            task.remainingTime = Int64(
                Double(task.totalBytes - task.downloadedBytes) / task.speed
            )
        }

        tasks[id] = task
        emit(task)
    }

    public func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        guard let id = downloadTasks[downloadTask.taskIdentifier] else {
            return
        }

        lock.lock()
        defer { lock.unlock() }

        guard var task = tasks[id] else { return }

        do {
            let destination = URL(fileURLWithPath: task.filePath)

            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }

            try FileManager.default.moveItem(
                at: location,
                to: destination
            )

            task.status = "completed"
            task.speed = 0
            task.remainingTime = nil
            task.error = nil

        } catch {
            task.status = "failed"
            task.error = error.localizedDescription
        }

        tasks[id] = task
        emit(task)
    }

    public func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        guard let id = downloadTasks[task.taskIdentifier] else {
            return
        }

        lock.lock()
        defer { lock.unlock() }

        downloadTasks.removeValue(forKey: task.taskIdentifier)

        if let error = error {
            let nsError = error as NSError

            if nsError.code == NSURLErrorCancelled {
                return
            }

            guard var current = tasks[id],
                  current.status == "downloading" else {
                return
            }

            current.status = "failed"
            current.error = error.localizedDescription
            current.speed = 0
            current.remainingTime = nil

            tasks[id] = current
            emit(current)
        }

        isDownloading = false
        processQueue()
    }
}
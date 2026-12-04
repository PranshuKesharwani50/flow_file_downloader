package com.flow.flow_file_downloader

import android.content.Context
import android.os.Environment
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.LinkedHashMap
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

data class FlowDownloadTask(
    val id: String,
    val fileName: String,
    val url: String,
    val filePath: String,
    val headers: Map<String, String>,
    val overwrite: Boolean,
    var downloadedBytes: Long = 0,
    var totalBytes: Long = 0,
    var speed: Double = 0.0,
    var remainingTime: Long? = null,
    var status: String = "queued",
    var error: String? = null,
    var generation: Int = 0,
    val createdAt: Long = System.currentTimeMillis()
) {
    fun toMap(): Map<String, Any?> {
        return mapOf(
            "id" to id,
            "fileName" to fileName,
            "url" to url,
            "filePath" to filePath,
            "downloadedBytes" to downloadedBytes,
            "totalBytes" to totalBytes,
            "speed" to speed,
            "remainingTime" to remainingTime,
            "status" to status,
            "error" to error,
            "createdAt" to createdAt
        )
    }
}

class FlowDownloadManager(
    context: Context,
    private val onEvent: (Map<String, Any?>) -> Unit
) {
    private val appContext = context.applicationContext
    private val tasks = LinkedHashMap<String, FlowDownloadTask>()
    private val connections = ConcurrentHashMap<String, HttpURLConnection>()
    private val executor = Executors.newSingleThreadExecutor()
    private val lock = Any()
    private var disposed = false

    fun download(
        id: String,
        fileName: String,
        url: String,
        directory: String?,
        headers: Map<String, String>,
        overwrite: Boolean
    ) {
        val safeName = File(fileName).name

        require(
            safeName.isNotBlank() &&
            safeName != "." &&
            safeName != ".." &&
            !fileName.contains("/") &&
            !fileName.contains("\\")
        ) {
            "Invalid file name"
        }

        val uri = URL(url)
        require(
            uri.protocol == "http" ||
            uri.protocol == "https"
        ) {
            "Only HTTP and HTTPS URLs are supported"
        }

        val targetDirectory = getDownloadDirectory(directory)

        val file = File(targetDirectory, safeName)

        synchronized(lock) {
            check(!disposed) {
                "Downloader has been disposed"
            }

            check(!tasks.containsKey(id)) {
                "Duplicate download ID"
            }

            if (file.exists()) {
                if (!overwrite) {
                    throw IllegalStateException(
                        "File already exists: $safeName"
                    )
                }

                if (!file.delete()) {
                    throw IllegalStateException(
                        "Unable to overwrite existing file: $safeName"
                    )
                }
            }

            val task = FlowDownloadTask(
                id = id,
                fileName = safeName,
                url = url,
                filePath = file.absolutePath,
                headers = headers,
                overwrite = overwrite
            )

            tasks[id] = task
            emit(task)
            enqueue(task)
        }
    }

    private fun getDownloadDirectory(directory: String?): File {
        val targetDirectory = if (directory.isNullOrBlank()) {
            Environment.getExternalStoragePublicDirectory(
                Environment.DIRECTORY_DOWNLOADS
            )
        } else {
            val customDirectory = File(directory)

            require(customDirectory.isAbsolute) {
                "Custom directory must be an absolute path"
            }

            customDirectory
        }

        if (!targetDirectory.exists()) {
            val created = targetDirectory.mkdirs()

            if (!created && !targetDirectory.exists()) {
                throw IllegalStateException(
                    "Unable to create directory: ${targetDirectory.absolutePath}"
                )
            }
        }

        require(targetDirectory.isDirectory) {
            "Invalid directory path: ${targetDirectory.absolutePath}"
        }

        require(targetDirectory.canWrite()) {
            "Directory is not writable: ${targetDirectory.absolutePath}"
        }

        return targetDirectory
    }

    private fun enqueue(task: FlowDownloadTask) {
        val generation = task.generation

        executor.execute {
            runDownload(task.id, generation)
        }
    }

    private fun runDownload(
        id: String,
        generation: Int
    ) {
        val task = synchronized(lock) {
            val current = tasks[id] ?: return

            if (
                current.generation != generation ||
                current.status != "queued"
            ) {
                return
            }

            current.status = "downloading"
            current.error = null
            emit(current)

            current
        }

        var connection: HttpURLConnection? = null

        try {
            val file = File(task.filePath)

            val existingBytes = if (file.exists()) {
                file.length()
            } else {
                0L
            }

            connection = URL(task.url)
                .openConnection() as HttpURLConnection

            connection.connectTimeout = 30000
            connection.readTimeout = 30000
            connection.requestMethod = "GET"
            connection.instanceFollowRedirects = true

            task.headers.forEach { (key, value) ->
                connection.setRequestProperty(key, value)
            }

            if (existingBytes > 0) {
                connection.setRequestProperty(
                    "Range",
                    "bytes=$existingBytes-"
                )
            }

            connections[id] = connection

            connection.connect()

            val responseCode = connection.responseCode

            if (
                responseCode != HttpURLConnection.HTTP_OK &&
                responseCode != HttpURLConnection.HTTP_PARTIAL
            ) {
                throw IllegalStateException(
                    "HTTP error: $responseCode"
                )
            }

            val append =
                responseCode == HttpURLConnection.HTTP_PARTIAL &&
                existingBytes > 0

            val startBytes = if (append) {
                existingBytes
            } else {
                0L
            }

            val contentLength = connection.contentLengthLong

            synchronized(lock) {
                if (task.generation != generation) return

                task.downloadedBytes = startBytes

                task.totalBytes = if (contentLength > 0) {
                    contentLength + startBytes
                } else {
                    0L
                }

                emit(task)
            }

            connection.inputStream.use { input ->
                FileOutputStream(file, append).use { output ->

                    val buffer = ByteArray(64 * 1024)

                    var lastUpdate = System.currentTimeMillis()
                    var lastBytes = startBytes

                    while (true) {
                        val bytesRead = input.read(buffer)

                        if (bytesRead == -1) break

                        synchronized(lock) {
                            if (
                                task.generation != generation ||
                                task.status != "downloading"
                            ) {
                                throw InterruptedException(
                                    "Download stopped"
                                )
                            }
                        }

                        output.write(buffer, 0, bytesRead)

                        val now = System.currentTimeMillis()

                        synchronized(lock) {
                            if (task.generation != generation) {
                                throw InterruptedException(
                                    "Download stopped"
                                )
                            }

                            task.downloadedBytes += bytesRead

                            if (now - lastUpdate >= 500) {
                                val elapsed =
                                    (now - lastUpdate) / 1000.0

                                val difference =
                                    task.downloadedBytes - lastBytes

                                task.speed = difference / elapsed

                                task.remainingTime =
                                    if (
                                        task.speed > 0 &&
                                        task.totalBytes > 0
                                    ) {
                                        (
                                            (task.totalBytes -
                                                task.downloadedBytes) /
                                                task.speed
                                        ).toLong()
                                    } else {
                                        null
                                    }

                                lastUpdate = now
                                lastBytes = task.downloadedBytes

                                emit(task)
                            }
                        }
                    }

                    output.flush()
                }
            }

            synchronized(lock) {
                if (task.generation != generation) return

                task.status = "completed"
                task.speed = 0.0
                task.remainingTime = null

                emit(task)
            }

        } catch (error: Exception) {
            synchronized(lock) {
                if (task.generation != generation) return

                if (
                    task.status == "paused" ||
                    task.status == "cancelled"
                ) {
                    return
                }

                task.status = "failed"
                task.error = error.message ?: "Download failed"
                task.speed = 0.0
                task.remainingTime = null

                emit(task)
            }

        } finally {
            connection?.disconnect()
            connections.remove(id)
        }
    }

    fun pause(id: String) {
        synchronized(lock) {
            val task = tasks[id] ?: return

            if (
                task.status != "queued" &&
                task.status != "downloading"
            ) return

            task.generation++
            task.status = "paused"
            task.speed = 0.0
            task.remainingTime = null

            connections[id]?.disconnect()

            emit(task)
        }
    }

    fun resume(id: String) {
        synchronized(lock) {
            val task = tasks[id] ?: return

            if (task.status != "paused") return

            task.generation++
            task.status = "queued"
            task.error = null

            emit(task)
            enqueue(task)
        }
    }

    fun cancel(id: String) {
        synchronized(lock) {
            val task = tasks[id] ?: return

            if (
                task.status == "completed" ||
                task.status == "cancelled"
            ) return

            task.generation++
            task.status = "cancelled"
            task.speed = 0.0
            task.remainingTime = null

            connections[id]?.disconnect()

            File(task.filePath).delete()

            task.downloadedBytes = 0

            emit(task)
        }
    }

    fun cancelAll() {
        val ids = synchronized(lock) {
            tasks.keys.toList()
        }

        ids.forEach {
            cancel(it)
        }
    }

    fun retry(id: String) {
        synchronized(lock) {
            val task = tasks[id] ?: return

            if (
                task.status != "failed" &&
                task.status != "cancelled"
            ) return

            task.generation++
            task.status = "queued"
            task.error = null
            task.speed = 0.0
            task.remainingTime = null

            emit(task)
            enqueue(task)
        }
    }

    fun getDownloads(): List<Map<String, Any?>> {
        return synchronized(lock) {
            tasks.values.map {
                it.toMap()
            }
        }
    }

    private fun emit(task: FlowDownloadTask) {
        onEvent(
            mapOf(
                "task" to task.toMap()
            )
        )
    }

    fun dispose() {
        synchronized(lock) {
            disposed = true

            connections.values.forEach {
                it.disconnect()
            }

            connections.clear()
        }

        executor.shutdownNow()
    }
}
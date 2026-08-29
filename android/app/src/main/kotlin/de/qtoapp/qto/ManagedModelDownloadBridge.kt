package de.qtoapp.qto

import android.app.DownloadManager
import android.content.Context
import android.net.ConnectivityManager
import android.net.Uri
import android.os.Environment
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class ManagedModelDownloadBridge(
    private val activity: MainActivity
) {
    companion object {
        private const val METHOD_CHANNEL = "mindflow/managed_model_downloads"
    }

    fun configure(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isActiveNetworkMetered" -> {
                        result.success(isActiveNetworkMetered())
                    }

                    "enqueueManagedModelDownload" -> {
                        enqueueManagedModelDownload(call.arguments as? Map<*, *>, result)
                    }

                    "queryManagedModelDownload" -> {
                        queryManagedModelDownload(call.arguments as? Map<*, *>, result)
                    }

                    "cancelManagedModelDownload" -> {
                        cancelManagedModelDownload(call.arguments as? Map<*, *>, result)
                    }

                    "deleteManagedModelDownloadArtifact" -> {
                        deleteManagedModelDownloadArtifact(call.arguments as? Map<*, *>, result)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun enqueueManagedModelDownload(
        arguments: Map<*, *>?,
        result: MethodChannel.Result
    ) {
        val downloadUrl = (arguments?.get("downloadUrl") as? String)?.trim()
        val fileName = (arguments?.get("fileName") as? String)?.trim()
        val displayName = arguments?.get("displayName") as? String ?: "AI model"
        val allowMetered = arguments?.get("allowMetered") as? Boolean ?: false
        if (downloadUrl.isNullOrBlank() || fileName.isNullOrBlank()) {
            result.error("invalid_args", "downloadUrl and fileName are required.", null)
            return
        }
        val downloadUri = Uri.parse(downloadUrl)
        if (!isApprovedDownloadUri(downloadUri)) {
            result.error(
                "unsafe_download_url",
                "Managed model downloads require an absolute HTTPS URL without user credentials.",
                null
            )
            return
        }
        if (!isSafeManagedFileName(fileName)) {
            result.error(
                "unsafe_file_name",
                "Managed model fileName must be a simple file name without path traversal.",
                null
            )
            return
        }

        val downloadManager =
            activity.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
        val downloadsDir = File(
            activity.getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS)
                ?: activity.cacheDir,
            "managed_models"
        )
        if ((!downloadsDir.exists() && !downloadsDir.mkdirs()) || !downloadsDir.isDirectory) {
            result.error(
                "staging_directory_unavailable",
                "The managed model staging directory is unavailable.",
                null
            )
            return
        }
        val stagingFile = File(downloadsDir, "$fileName.download")
        if (stagingFile.exists() && !stagingFile.delete()) {
            result.error(
                "staging_cleanup_failed",
                "The previous managed model staging file could not be removed.",
                null
            )
            return
        }

        val request = DownloadManager.Request(downloadUri)
            .setTitle(displayName)
            .setDescription("Downloading offline AI model")
            .setAllowedOverMetered(allowMetered)
            .setAllowedOverRoaming(false)
            .setMimeType("application/octet-stream")
            .setNotificationVisibility(
                DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED
            )
            .setDestinationUri(Uri.fromFile(stagingFile))

        val downloadId = downloadManager.enqueue(request)
        result.success(
            mapOf(
                "downloadId" to downloadId,
                "stagingPath" to stagingFile.absolutePath
            )
        )
    }

    private fun isActiveNetworkMetered(): Boolean {
        val connectivityManager =
            activity.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        return connectivityManager.isActiveNetworkMetered
    }

    private fun queryManagedModelDownload(
        arguments: Map<*, *>?,
        result: MethodChannel.Result
    ) {
        val rawDownloadId = arguments?.get("downloadId") as? Number
        if (rawDownloadId == null) {
            result.error("invalid_args", "downloadId is required.", null)
            return
        }
        val downloadId = rawDownloadId.toLong()
        val downloadManager =
            activity.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
        val query = DownloadManager.Query().setFilterById(downloadId)
        downloadManager.query(query).use { cursor ->
            if (cursor == null || !cursor.moveToFirst()) {
                result.success(
                    mapOf(
                        "state" to "not_found",
                        "downloadedBytes" to 0,
                        "totalBytes" to 0
                    )
                )
                return
            }

            val status = cursor.getInt(
                cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS)
            )
            val downloadedBytes = cursor.getLong(
                cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR)
            )
            val totalBytes = cursor.getLong(
                cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_TOTAL_SIZE_BYTES)
            )
            val localUri = cursor.getString(
                cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_LOCAL_URI)
            )
            val reason = cursor.getInt(
                cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_REASON)
            )
            result.success(
                mapOf(
                    "state" to statusToString(status),
                    "statusDetail" to statusDetailString(status, reason),
                    "downloadedBytes" to downloadedBytes.coerceAtLeast(0),
                    "totalBytes" to totalBytes.coerceAtLeast(0),
                    "localPath" to localUriToPath(localUri),
                    "failureReason" to reasonToString(status, reason)
                )
            )
        }
    }

    private fun cancelManagedModelDownload(
        arguments: Map<*, *>?,
        result: MethodChannel.Result
    ) {
        val rawDownloadId = arguments?.get("downloadId") as? Number
        val stagingPath = arguments?.get("stagingPath") as? String
        if (rawDownloadId != null) {
            val downloadManager =
                activity.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
            downloadManager.remove(rawDownloadId.toLong())
        }
        if (!stagingPath.isNullOrBlank()) {
            File(stagingPath).delete()
        }
        result.success(true)
    }

    private fun deleteManagedModelDownloadArtifact(
        arguments: Map<*, *>?,
        result: MethodChannel.Result
    ) {
        val stagingPath = arguments?.get("stagingPath") as? String
        if (!stagingPath.isNullOrBlank()) {
            File(stagingPath).delete()
        }
        result.success(true)
    }

    private fun statusToString(status: Int): String {
        return when (status) {
            DownloadManager.STATUS_PENDING -> "pending"
            DownloadManager.STATUS_RUNNING -> "running"
            DownloadManager.STATUS_PAUSED -> "paused"
            DownloadManager.STATUS_SUCCESSFUL -> "successful"
            DownloadManager.STATUS_FAILED -> "failed"
            else -> "not_found"
        }
    }

    private fun localUriToPath(localUri: String?): String? {
        if (localUri.isNullOrBlank()) {
            return null
        }
        val uri = Uri.parse(localUri)
        return if (uri.scheme == "file") uri.path else null
    }

    private fun reasonToString(status: Int, reason: Int): String? {
        return when (status) {
            DownloadManager.STATUS_FAILED -> failureReasonString(reason)
            DownloadManager.STATUS_PAUSED -> pauseReasonString(reason)
            else -> null
        }
    }

    private fun statusDetailString(status: Int, reason: Int): String {
        return when (status) {
            DownloadManager.STATUS_PENDING -> "queued"
            DownloadManager.STATUS_RUNNING -> "downloading"
            DownloadManager.STATUS_PAUSED -> pauseReasonString(reason) ?: "paused_by_system"
            DownloadManager.STATUS_SUCCESSFUL -> "download_complete"
            DownloadManager.STATUS_FAILED -> failureStatusDetailString(reason)
            else -> "not_found"
        }
    }

    private fun pauseReasonString(reason: Int): String? {
        return when (reason) {
            DownloadManager.PAUSED_WAITING_TO_RETRY -> "waiting_to_retry"
            DownloadManager.PAUSED_WAITING_FOR_NETWORK -> "waiting_for_network"
            DownloadManager.PAUSED_QUEUED_FOR_WIFI -> "queued_for_wifi"
            DownloadManager.PAUSED_UNKNOWN -> "paused_by_system"
            else -> "paused_by_system"
        }
    }

    private fun failureReasonString(reason: Int): String {
        return when (reason) {
            DownloadManager.ERROR_CANNOT_RESUME -> "download_cannot_resume"
            DownloadManager.ERROR_DEVICE_NOT_FOUND -> "download_device_not_found"
            DownloadManager.ERROR_FILE_ALREADY_EXISTS -> "download_file_exists"
            DownloadManager.ERROR_FILE_ERROR -> "download_file_error"
            DownloadManager.ERROR_HTTP_DATA_ERROR -> "download_http_data_error"
            DownloadManager.ERROR_INSUFFICIENT_SPACE -> "download_insufficient_space"
            DownloadManager.ERROR_TOO_MANY_REDIRECTS -> "download_too_many_redirects"
            DownloadManager.ERROR_UNHANDLED_HTTP_CODE -> "download_unhandled_http_code"
            DownloadManager.ERROR_UNKNOWN -> "download_failed_unknown"
            else -> "download_manager_failed:$reason"
        }
    }

    private fun failureStatusDetailString(reason: Int): String {
        return when (reason) {
            DownloadManager.ERROR_HTTP_DATA_ERROR,
            DownloadManager.ERROR_TOO_MANY_REDIRECTS,
            DownloadManager.ERROR_UNHANDLED_HTTP_CODE -> "download_failed_http"
            DownloadManager.ERROR_INSUFFICIENT_SPACE -> "download_failed_no_space"
            DownloadManager.ERROR_CANNOT_RESUME -> "download_failed_cannot_resume"
            DownloadManager.ERROR_DEVICE_NOT_FOUND -> "download_failed_storage_unavailable"
            DownloadManager.ERROR_FILE_ALREADY_EXISTS,
            DownloadManager.ERROR_FILE_ERROR -> "download_failed_storage_error"
            DownloadManager.ERROR_UNKNOWN -> "download_failed_unknown"
            else -> "download_failed"
        }
    }

    private fun isApprovedDownloadUri(uri: Uri): Boolean {
        return uri.isAbsolute &&
            uri.scheme.equals("https", ignoreCase = true) &&
            !uri.host.isNullOrBlank() &&
            uri.userInfo == null
    }

    private fun isSafeManagedFileName(fileName: String): Boolean {
        return fileName.isNotEmpty() &&
            fileName != "." &&
            fileName != ".." &&
            !fileName.contains("..") &&
            !fileName.contains('/') &&
            !fileName.contains('\\') &&
            !fileName.contains('\u0000')
    }
}

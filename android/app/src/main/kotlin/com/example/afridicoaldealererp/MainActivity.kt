package com.example.afridicoaldealererp

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val exportChannel = "afridicoal/report_exports"
    private val saveWorkbookRequest = 7201
    private var pendingBytes: ByteArray? = null
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, exportChannel)
            .setMethodCallHandler { call, result ->
                if (call.method != "saveWorkbook") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (pendingResult != null) {
                    result.error("EXPORT_BUSY", "A file save is already in progress.", null)
                    return@setMethodCallHandler
                }
                val fileName = call.argument<String>("fileName")
                val bytes = call.argument<ByteArray>("bytes")
                if (fileName.isNullOrBlank() || bytes == null) {
                    result.error("INVALID_EXPORT", "Workbook name or bytes are missing.", null)
                    return@setMethodCallHandler
                }
                pendingBytes = bytes
                pendingResult = result
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
                    putExtra(Intent.EXTRA_TITLE, fileName)
                    addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                }
                try {
                    startActivityForResult(intent, saveWorkbookRequest)
                } catch (error: Exception) {
                    pendingBytes = null
                    pendingResult = null
                    result.error("EXPORT_FAILED", error.message, null)
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != saveWorkbookRequest) return
        val result = pendingResult ?: return
        val bytes = pendingBytes
        pendingResult = null
        pendingBytes = null
        if (resultCode != Activity.RESULT_OK || data?.data == null || bytes == null) {
            result.success(null)
            return
        }
        try {
            val uri = data.data!!
            val stream = contentResolver.openOutputStream(uri)
                ?: throw IllegalStateException("Unable to open the selected file.")
            stream.use { it.write(bytes) }
            result.success(uri.toString())
        } catch (error: Exception) {
            result.error("EXPORT_FAILED", error.message, null)
        }
    }
}

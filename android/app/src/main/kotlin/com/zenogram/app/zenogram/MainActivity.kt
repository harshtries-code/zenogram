package com.zenogram.app.zenogram

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val pendingSharedFiles = mutableListOf<Map<String, String>>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "zenogram/share",
        ).setMethodCallHandler { call, result ->
            if (call.method == "getSharedFiles") {
                result.success(pendingSharedFiles.toList())
                pendingSharedFiles.clear()
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleShareIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleShareIntent(intent)
    }

    private fun handleShareIntent(intent: Intent?) {
        if (intent == null) {
            return
        }
        val action = intent.action
        if (action != Intent.ACTION_SEND && action != Intent.ACTION_SEND_MULTIPLE) {
            return
        }
        if (action == Intent.ACTION_SEND_MULTIPLE) {
            val uris =
                if (android.os.Build.VERSION.SDK_INT >= 33) {
                    intent.getParcelableArrayListExtra(
                        Intent.EXTRA_STREAM,
                        Uri::class.java,
                    )
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM)
                } ?: return
            for (uri in uris) {
                stageUri(uri)
            }
        } else {
            val uri: Uri? =
                if (android.os.Build.VERSION.SDK_INT >= 33) {
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(Intent.EXTRA_STREAM)
                }
            if (uri != null) {
                stageUri(uri)
            } else {
                val text = intent.getStringExtra(Intent.EXTRA_TEXT)
                if (!text.isNullOrEmpty()) {
                    stageText(text)
                }
            }
        }
    }

    private fun stageUri(uri: Uri) {
        try {
            val name = displayNameFor(uri) ?: "shared-${System.currentTimeMillis()}"
            val target = File(sharedDir(), sanitize(name))
            contentResolver.openInputStream(uri)?.use { input ->
                target.outputStream().use { output -> input.copyTo(output) }
            } ?: return
            pendingSharedFiles.add(mapOf("path" to target.absolutePath, "name" to name))
        } catch (_: Exception) {
            // Unreadable share entries are skipped; the rest still import.
        }
    }

    private fun stageText(text: String) {
        try {
            val name = "shared-text-${System.currentTimeMillis()}.txt"
            val target = File(sharedDir(), name)
            target.writeText(text)
            pendingSharedFiles.add(mapOf("path" to target.absolutePath, "name" to name))
        } catch (_: Exception) {
            // Storage failures here surface when the vault upload runs.
        }
    }

    private fun sharedDir(): File {
        val dir = File(cacheDir, "shared_imports")
        if (!dir.exists()) {
            dir.mkdirs()
        }
        return dir
    }

    private fun displayNameFor(uri: Uri): String? {
        if (uri.scheme == "file") {
            return uri.lastPathSegment
        }
        return try {
            contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (index != -1 && cursor.moveToFirst()) cursor.getString(index) else null
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun sanitize(name: String): String {
        val cleaned = name.replace(Regex("[^A-Za-z0-9._-]+"), "_").trim('_')
        if (cleaned.isEmpty() || cleaned == "." || cleaned == "..") {
            return "shared-${System.currentTimeMillis()}"
        }
        return cleaned.takeLast(120)
    }
}

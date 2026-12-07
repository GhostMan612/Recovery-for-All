// android/app/src/main/kotlin/com/recoveryforall/SharedGgufStoreChannel.kt
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

package com.recoveryforall

import android.content.Intent
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.DocumentsContract
import androidx.activity.result.contract.ActivityResultContracts
import androidx.documentfile.provider.DocumentFile
import androidx.fragment.app.FragmentActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.IOException
import java.security.MessageDigest
import java.util.UUID
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Storage Access Framework bridge for the shared GGUF model store
 * (spec §2 D2/D3/D5, §5–§9).
 *
 * The user picks a folder once through the system tree picker — the
 * `.Sovereign_GGUFs` folder itself at the root of internal storage
 * (canonical: `/storage/emulated/0/.Sovereign_GGUFs`), or any other
 * parent, in which case this channel creates or adopts the hidden
 * `.Sovereign_GGUFs` folder inside it. The picked tree itself is never
 * nested: a picked `.Sovereign_GGUFs` is adopted directly (spec D2 —
 * Android 11+ cannot pick the storage root itself, so the folder
 * itself is the grant). This channel lists and hashes its `.gguf`
 * files, copies verified downloads into it, maintains `models.json`,
 * and opens model files as file descriptors so llama.cpp can load them
 * from `/proc/self/fd/<n>` without copying them into app-private storage.
 *
 * SAF only: no `MANAGE_EXTERNAL_STORAGE`, no `Android/data` sharing.
 * The shared folder is untrusted input — the Dart side verifies SHA-256
 * before first load, always (spec D4); this channel never decides a file
 * is safe, it only moves bytes.
 *
 * Error codes: `grant-lost` (the persisted SAF grant is gone — the Dart
 * side re-prompts, never silently falls back), `no-grant`, `bad-input`,
 * `not-found`, `io-error`.
 */
class SharedGgufStoreChannel(private val activity: FragmentActivity) :
    MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.recoveryforall/shared_gguf_store"

        /** Exact folder name (spec D1), decided by Glenn — do not rename. */
        const val STORE_FOLDER_NAME = ".Sovereign_GGUFs"

        const val INDEX_FILE_NAME = "models.json"

        /** Header bytes the Dart scanner reads per file (spec §5). */
        const val DEFAULT_HEADER_BYTES = 1024 * 1024
    }

    private val contentResolver = activity.contentResolver

    /** Serializes file work; heavy ops (hash, copy) never block the UI. */
    private val fileExecutor: ExecutorService =
        Executors.newSingleThreadExecutor()

    /** Open fds held for loaded models (spec D5); closed on unload. */
    private val openFds = mutableMapOf<String, ParcelFileDescriptor>()

    /** Pending picker result, completed by the launcher callback. */
    private var pendingPickResult: MethodChannel.Result? = null

    private val pickTreeLauncher =
        activity.registerForActivityResult(
            ActivityResultContracts.OpenDocumentTree(),
        ) { uri: Uri? ->
            val result = pendingPickResult
            pendingPickResult = null
            if (result == null) return@registerForActivityResult
            if (uri == null) {
                // User cancelled the picker — a null result, not an error.
                result.success(null)
                return@registerForActivityResult
            }
            try {
                contentResolver.takePersistableUriPermission(
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                        Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
                )
            } catch (e: SecurityException) {
                result.error("no-grant", "Could not persist the folder grant: ${e.message}", null)
                return@registerForActivityResult
            }
            result.success(uri.toString())
        }

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL_NAME).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickTree" -> {
                if (pendingPickResult != null) {
                    result.error("io-error", "A folder pick is already in progress", null)
                    return
                }
                pendingPickResult = result
                activity.runOnUiThread {
                    // No initial URI: Android 11+ SAF cannot take the
                    // storage root as an initial URI, so the picker opens
                    // at the system default and the Dart onboarding steers
                    // the user to pick the `.Sovereign_GGUFs` folder itself
                    // at the top level of internal storage.
                    pickTreeLauncher.launch(null)
                }
            }
            // Everything below touches the filesystem and runs on the file
            // executor so a 2 GB hash or copy never stalls the UI thread.
            "checkGrant" -> runOnFileThread(result) {
                val treeUri = requiredUri(call, "treeUri")
                result.success(hasPersistedGrant(treeUri))
            }
            "ensureStoreFolder" -> runOnFileThread(result) {
                val treeUri = requiredUri(call, "treeUri")
                requireGrant(treeUri)
                val picked = DocumentFile.fromTreeUri(activity, treeUri)
                    ?: throw IoError("Could not open the picked folder")
                // Folder-itself grant (spec D2): Android 11+ SAF cannot
                // pick the storage root, so onboarding steers the user to
                // pick the `.Sovereign_GGUFs` folder itself. When the
                // picked tree IS the store folder, adopt it directly —
                // never create a nested `.Sovereign_GGUFs` inside it, or
                // no Sovereign app would share the same folder. Its
                // parent is the storage root, which a tree URI cannot
                // name, so the display name is the fixed
                // "Internal storage"; the folderUri is authoritative.
                // A picked *file* with the store name falls through to
                // the parent branch below and fails at createDirectory
                // rather than being adopted.
                if (picked.isDirectory && picked.name == STORE_FOLDER_NAME) {
                    result.success(
                        mapOf(
                            "treeUri" to treeUri.toString(),
                            "folderUri" to treeUri.toString(),
                            "parentName" to "Internal storage",
                        ),
                    )
                } else {
                    val existing = picked.findFile(STORE_FOLDER_NAME)
                    if (existing != null && !existing.isDirectory) {
                        // A stray *file* with the store name:
                        // adopt-if-exists only ever applies to a
                        // directory. Refuse rather than treating a file
                        // as the model folder.
                        throw IoError(
                            "$STORE_FOLDER_NAME exists in the picked folder " +
                                "but is a file, not a folder",
                        )
                    }
                    val folder = existing
                        ?: picked.createDirectory(STORE_FOLDER_NAME)
                        ?: throw IoError("Could not create $STORE_FOLDER_NAME")
                    result.success(
                        mapOf(
                            "treeUri" to treeUri.toString(),
                            "folderUri" to folder.uri.toString(),
                            "parentName" to (picked.name ?: "Internal storage"),
                        ),
                    )
                }
            }
            "getTreeDisplayName" -> runOnFileThread(result) {
                val treeUri = requiredUri(call, "treeUri")
                val doc = DocumentFile.fromTreeUri(activity, treeUri)
                result.success(doc?.name)
            }
            "listStoreFiles" -> runOnFileThread(result) {
                val folderUri = requiredUri(call, "folderUri")
                val folder = documentFor(folderUri)
                    ?: throw IoError("Shared folder not found")
                val files = folder.listFiles().map { child ->
                    mapOf(
                        "name" to (child.name ?: ""),
                        "uri" to child.uri.toString(),
                        "sizeBytes" to child.length(),
                        "lastModified" to child.lastModified(),
                    )
                }
                result.success(files)
            }
            "readHeaderBytes" -> runOnFileThread(result) {
                val uri = requiredUri(call, "uri")
                val maxBytes = (call.argument<Int>("maxBytes") ?: DEFAULT_HEADER_BYTES)
                    .coerceIn(1, 8 * 1024 * 1024)
                val bytes = contentResolver.openInputStream(uri)?.use { input ->
                    val buffer = ByteArray(maxBytes)
                    var read = 0
                    while (read < maxBytes) {
                        val n = input.read(buffer, read, maxBytes - read)
                        if (n < 0) break
                        read += n
                    }
                    buffer.copyOf(read)
                } ?: throw IoError("Could not open file for reading")
                result.success(bytes)
            }
            "sha256File" -> runOnFileThread(result) {
                val uri = requiredUri(call, "uri")
                val digest = MessageDigest.getInstance("SHA-256")
                contentResolver.openInputStream(uri)?.use { input ->
                    val buffer = ByteArray(256 * 1024)
                    while (true) {
                        val n = input.read(buffer)
                        if (n < 0) break
                        digest.update(buffer, 0, n)
                    }
                } ?: throw IoError("Could not open file for hashing")
                val hex = digest.digest().joinToString("") { "%02x".format(it) }
                result.success(hex)
            }
            "openModelFd" -> runOnFileThread(result) {
                val uri = requiredUri(call, "uri")
                val pfd = contentResolver.openFileDescriptor(uri, "r")
                    ?: throw IoError("Could not open model file descriptor")
                val handle = UUID.randomUUID().toString()
                synchronized(openFds) { openFds[handle] = pfd }
                result.success(
                    mapOf(
                        "handle" to handle,
                        "fd" to pfd.fd,
                        "path" to "/proc/self/fd/${pfd.fd}",
                    ),
                )
            }
            "closeModelFd" -> runOnFileThread(result) {
                val handle = call.argument<String>("handle")
                    ?: throw BadInput("handle is required")
                val pfd = synchronized(openFds) { openFds.remove(handle) }
                try {
                    pfd?.close()
                } catch (_: IOException) {
                    // Best effort — the fd is gone from the map either way.
                }
                result.success(pfd != null)
            }
            "copyIntoStore" -> runOnFileThread(result) {
                val folderUri = requiredUri(call, "folderUri")
                val fileName = requiredBareFileName(call, "fileName")
                val sourcePath = call.argument<String>("sourcePath")
                    ?: throw BadInput("sourcePath is required")
                requireGrant(folderUri)
                val folder = documentFor(folderUri)
                    ?: throw IoError("Shared folder not found")
                val source = File(sourcePath)
                if (!source.isFile) throw IoError("Source file not found")
                // Re-download / re-migration overwrites: remove the old
                // entry first so createFile never leaves a duplicate.
                folder.findFile(fileName)?.delete()
                val created = folder.createFile("application/octet-stream", fileName)
                    ?: throw IoError("Could not create $fileName in the shared folder")
                try {
                    var copied = 0L
                    contentResolver.openOutputStream(created.uri)?.use { output ->
                        FileInputStream(source).use { input ->
                            val buffer = ByteArray(256 * 1024)
                            while (true) {
                                val n = input.read(buffer)
                                if (n < 0) break
                                output.write(buffer, 0, n)
                                copied += n
                            }
                            output.flush()
                        }
                    } ?: throw IoError("Could not open the shared file for writing")
                    result.success(
                        mapOf(
                            "uri" to created.uri.toString(),
                            "bytes" to copied,
                        ),
                    )
                } catch (e: Exception) {
                    // A failed or cancelled copy leaves no partial file in
                    // the shared folder (spec §7).
                    try {
                        created.delete()
                    } catch (_: Exception) {
                    }
                    throw e
                }
            }
            "deleteStoreFile" -> runOnFileThread(result) {
                val uri = requiredUri(call, "uri")
                val doc = documentFor(uri)
                result.success(doc?.delete() ?: false)
            }
            "readTextFile" -> runOnFileThread(result) {
                val uri = requiredUri(call, "uri")
                val text = contentResolver.openInputStream(uri)?.use { input ->
                    input.bufferedReader(Charsets.UTF_8).readText()
                } ?: throw IoError("Could not open file for reading")
                result.success(text)
            }
            "writeTextFile" -> runOnFileThread(result) {
                val folderUri = requiredUri(call, "folderUri")
                val fileName = requiredBareFileName(call, "fileName")
                val content = call.argument<String>("content")
                    ?: throw BadInput("content is required")
                requireGrant(folderUri)
                val folder = documentFor(folderUri)
                    ?: throw IoError("Shared folder not found")
                // Atomic write (spec D7): temp + rename. A crash mid-write
                // leaves the old index intact, never a half-written one.
                val tmpName = "$fileName.tmp"
                folder.findFile(tmpName)?.delete()
                val tmp = folder.createFile("application/json", tmpName)
                    ?: throw IoError("Could not create $tmpName")
                try {
                    contentResolver.openOutputStream(tmp.uri)?.use { output ->
                        output.write(content.toByteArray(Charsets.UTF_8))
                        output.flush()
                    } ?: throw IoError("Could not write $tmpName")
                    folder.findFile(fileName)?.delete()
                    val renamed = DocumentsContract.renameDocument(
                        contentResolver,
                        tmp.uri,
                        fileName,
                    ) ?: throw IoError("Could not publish $fileName")
                    result.success(renamed.toString())
                } catch (e: Exception) {
                    try {
                        tmp.delete()
                    } catch (_: Exception) {
                    }
                    throw e
                }
            }
            else -> result.notImplemented()
        }
    }

    // ---- helpers ----

    private fun runOnFileThread(
        result: MethodChannel.Result,
        block: () -> Unit,
    ) {
        fileExecutor.execute {
            try {
                block()
            } catch (e: GrantLost) {
                result.error("grant-lost", e.message, null)
            } catch (e: BadInput) {
                result.error("bad-input", e.message, null)
            } catch (e: IoError) {
                result.error("io-error", e.message, null)
            } catch (e: Exception) {
                result.error("io-error", e.message ?: e.toString(), null)
            }
        }
    }

    private fun requiredUri(call: MethodCall, key: String): Uri {
        val raw = call.argument<String>(key)
            ?: throw BadInput("$key is required")
        return Uri.parse(raw)
    }

    private fun requiredBareFileName(call: MethodCall, key: String): String {
        val name = call.argument<String>(key)
            ?: throw BadInput("$key is required")
        if (!isBareFileName(name)) throw BadInput("$key must be a bare filename")
        return name
    }

    /** A bare filename: no separators, no parent traversal (spec §4). */
    private fun isBareFileName(name: String): Boolean {
        if (name.isEmpty()) return false
        if (name == "." || name == "..") return false
        if (name.contains('/') || name.contains('\\')) return false
        return true
    }

    private fun documentFor(uri: Uri): DocumentFile? =
        DocumentFile.fromSingleUri(activity, uri)

    private fun hasPersistedGrant(uri: Uri): Boolean {
        return contentResolver.persistedUriPermissions.any {
            it.uri == uri && it.isReadPermission && it.isWritePermission
        }
    }

    /** True when [uri] is the granted tree itself or a document under it. */
    private fun isUnderPersistedGrant(uri: Uri): Boolean {
        if (hasPersistedGrant(uri)) return true
        val raw = uri.toString()
        return contentResolver.persistedUriPermissions.any {
            it.isReadPermission && it.isWritePermission &&
                raw.startsWith("${it.uri}/")
        }
    }

    private fun requireGrant(treeOrFolderUri: Uri) {
        // The folder URI derives from the tree URI, so the persisted grant
        // is held on the tree: a folder document URI is covered when it
        // sits under a persisted tree URI (checked with a `/` boundary so
        // `.../Documents` never matches `.../Documents2`).
        if (isUnderPersistedGrant(treeOrFolderUri)) return
        throw GrantLost(
            "The shared folder grant is gone (revoked or app data cleared). " +
                "Pick the folder again to reconnect.",
        )
    }

    private class GrantLost(message: String) : Exception(message)
    private class BadInput(message: String) : Exception(message)
    private class IoError(message: String) : Exception(message)
}

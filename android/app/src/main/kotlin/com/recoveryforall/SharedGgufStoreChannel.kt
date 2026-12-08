// android/app/src/main/kotlin/com/recoveryforall/SharedGgufStoreChannel.kt
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

package com.recoveryforall

import android.content.Intent
import android.net.Uri
import android.os.Environment
import android.os.ParcelFileDescriptor
import android.os.StatFs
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
 * (spec §2 D2/D3/D5, §5–§9; hardened global path D9–D13).
 *
 * The user picks a parent folder once (canonical: Documents) through the
 * system tree picker. This channel creates or adopts the hidden
 * `.Sovereign_GGUFs` folder inside it, lists and hashes its `.gguf`
 * files, copies verified downloads into it, maintains `models.json`,
 * and opens model files as file descriptors so llama.cpp can load them
 * from `/proc/self/fd/<n>` without copying them into app-private storage.
 *
 * Hardened status quo (adopted 7 Dec 2026): the picker opens at the
 * canonical folder (D9 `EXTRA_INITIAL_URI` hint); the folder is
 * resolved by its stored document ID with a name-lookup fallback (D10);
 * a persisted grant whose stored tree URI is gone can be recovered on
 * startup (D11 `listPersistedGrants` + `resolveStoreFolder`).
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
                    // D9 convergence hint: open the picker at the canonical
                    // `Documents/.Sovereign_GGUFs` folder when it exists.
                    // A display hint only — it grants nothing and does not
                    // force the pick. Falls back to the picker's default
                    // location when the folder does not exist yet (device
                    // leg T1 confirms the exact behaviour).
                    pickTreeLauncher.launch(canonicalFolderUri())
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
                val parent = DocumentFile.fromTreeUri(activity, treeUri)
                    ?: throw IoError("Could not open the picked folder")
                val folderDocId = call.argument<String>("folderDocId")
                val folder = findStoreFolder(treeUri, parent, folderDocId)
                    ?: parent.createDirectory(STORE_FOLDER_NAME)
                    ?: throw IoError("Could not create $STORE_FOLDER_NAME")
                result.success(
                    mapOf(
                        "treeUri" to treeUri.toString(),
                        "folderUri" to folder.uri.toString(),
                        "parentName" to (parent.name ?: "Documents"),
                        "folderDocId" to DocumentsContract.getDocumentId(folder.uri),
                    ),
                )
            }
            // D10 read-only resolution (no creation): used by the Dart
            // grant-recovery path (D11) to check whether a persisted
            // grant's tree actually contains the shared folder. Returns
            // null when the folder is not there.
            "resolveStoreFolder" -> runOnFileThread(result) {
                val treeUri = requiredUri(call, "treeUri")
                requireGrant(treeUri)
                val parent = DocumentFile.fromTreeUri(activity, treeUri)
                    ?: throw IoError("Could not open the picked folder")
                val folderDocId = call.argument<String>("folderDocId")
                val folder = findStoreFolder(treeUri, parent, folderDocId)
                if (folder == null) {
                    result.success(null)
                } else {
                    result.success(
                        mapOf(
                            "treeUri" to treeUri.toString(),
                            "folderUri" to folder.uri.toString(),
                            "parentName" to (parent.name ?: "Documents"),
                            "folderDocId" to DocumentsContract.getDocumentId(folder.uri),
                        ),
                    )
                }
            }
            // D11: every persisted SAF grant this app holds, so the Dart
            // side can recover a grant whose stored tree URI is gone
            // (e.g. app data cleared) instead of re-prompting.
            "listPersistedGrants" -> runOnFileThread(result) {
                val grants = contentResolver.persistedUriPermissions.map { perm ->
                    mapOf(
                        "uri" to perm.uri.toString(),
                        "read" to perm.isReadPermission,
                        "write" to perm.isWritePermission,
                    )
                }
                result.success(grants)
            }
            // D6/D14 free-space gate: usable bytes on the binding volume
            // for a download. The download streams to the app cache
            // (temp) and then copies into the shared folder, so both
            // volumes need headroom — the two are usually the same volume
            // on a phone, but when they differ the smaller one binds.
            // Returns -1 when either volume cannot be read (the Dart
            // side skips the gate then — a failed stat must not brick
            // downloads).
            "freeSpaceBytes" -> runOnFileThread(result) {
                val cacheFree = usableBytes(activity.cacheDir)
                val externalFree =
                    usableBytes(Environment.getExternalStorageDirectory())
                if (cacheFree < 0 || externalFree < 0) {
                    result.success(-1L)
                } else {
                    result.success(minOf(cacheFree, externalFree))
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

    /**
     * D9 convergence hint: the document URI of the canonical
     * `Documents/.Sovereign_GGUFs` folder, passed as
     * `EXTRA_INITIAL_URI` so the tree picker opens there. A display
     * hint only — the picker falls back per platform behaviour when
     * the folder does not exist yet (device leg T1). Null when the URI
     * cannot be built, in which case the picker opens at its default.
     */
    private fun canonicalFolderUri(): Uri? {
        return try {
            DocumentsContract.buildDocumentUri(
                "com.android.externalstorage.documents",
                "primary:Documents/$STORE_FOLDER_NAME",
            )
        } catch (_: Exception) {
            null
        }
    }

    /**
     * D10 rename-resilient folder resolution: resolve
     * `.Sovereign_GGUFs` by its stored document ID first, falling back
     * to the name lookup + adopt. The document ID is the folder's
     * identity, so a rename that keeps the ID resolves instead of
     * orphaning the models into a second empty folder; when the ID no
     * longer resolves (renamed/moved/deleted on a provider whose IDs
     * are path-derived), the name lookup adopts or recreates the folder
     * and the caller stores the fresh ID. Returns null when the folder
     * is neither found by ID nor by name (read-only callers treat that
     * as "not there"; `ensureStoreFolder` creates it). A stray *file*
     * with the store name is refused rather than adopted as a folder.
     */
    private fun findStoreFolder(
        treeUri: Uri,
        parent: DocumentFile,
        folderDocId: String?,
    ): DocumentFile? {
        if (!folderDocId.isNullOrEmpty()) {
            try {
                val docUri =
                    DocumentsContract.buildDocumentUriUsingTree(
                        treeUri,
                        folderDocId,
                    )
                val byId = DocumentFile.fromSingleUri(activity, docUri)
                if (byId != null && byId.exists() && byId.isDirectory) {
                    return byId
                }
                // ID no longer resolves: fall through to the name lookup.
            } catch (_: Exception) {
                // Fall through to the name lookup.
            }
        }
        val existing = parent.findFile(STORE_FOLDER_NAME)
        if (existing != null && !existing.isDirectory) {
            throw IoError(
                "$STORE_FOLDER_NAME exists in the picked folder " +
                    "but is a file, not a folder",
            )
        }
        return existing
    }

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

    /** Usable bytes on [dir]'s volume, or -1 when it cannot be read. */
    private fun usableBytes(dir: java.io.File?): Long {
        if (dir == null) return -1L
        return try {
            StatFs(dir.path).availableBytes
        } catch (_: Exception) {
            -1L
        }
    }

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

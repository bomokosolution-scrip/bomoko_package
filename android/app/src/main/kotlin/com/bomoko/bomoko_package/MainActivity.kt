package com.bomoko.bomoko_package

import android.app.Activity
import android.app.PendingIntent
import android.content.ContentValues
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import android.util.LruCache
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.InputStream
import java.io.OutputStream
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.zip.ZipEntry
import java.util.zip.ZipFile
import java.util.zip.ZipInputStream
import java.util.zip.ZipOutputStream

class MainActivity : FlutterActivity() {

    private val channelName = "com.bomoko.package/native"
    private val pickRequest = 4201
    private val storageRequest = 4202
    private val io = Executors.newFixedThreadPool(3)
    private val main = Handler(Looper.getMainLooper())
    private var pickResult: MethodChannel.Result? = null
    private var uninstallResult: MethodChannel.Result? = null
    private val uninstallRequest = 4203

    private val iconCache = object : LruCache<String, ByteArray>(6 * 1024 * 1024) {
        override fun sizeOf(key: String, value: ByteArray) = value.size
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result -> handle(call, result) }
    }

    // ------------------------------------------------------------------ dispatch

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getApps" -> async(result) { getApps() }
            "getIcon" -> async(result) { getIcon(call.argument<String>("package")!!) }
            "getDetails" -> async(result) { getDetails(call.argument<String>("package")!!) }
            "export" -> exportApp(call.argument<String>("package")!!, result)
            "launch" -> {
                val i = packageManager.getLaunchIntentForPackage(call.argument<String>("package")!!)
                if (i == null) result.success(false) else {
                    i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(i); result.success(true)
                }
            }
            "openSettings" -> {
                startActivity(
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.parse("package:" + call.argument<String>("package")!!))
                )
                result.success(true)
            }
            "uninstall" -> {
                startActivity(
                    Intent(Intent.ACTION_DELETE, Uri.parse("package:" + call.argument<String>("package")!!))
                )
                result.success(true)
            }
            "canInstall" -> result.success(
                if (Build.VERSION.SDK_INT >= 26) packageManager.canRequestPackageInstalls() else true
            )
            "openInstallSettings" -> {
                if (Build.VERSION.SDK_INT >= 26) {
                    startActivity(
                        Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))
                    )
                }
                result.success(true)
            }
            "inspect" -> async(result) { inspectFile(call.argument<String>("path")!!) }
            "listApk" -> async(result) { listApk(call.argument<String>("path")!!) }
            "readEntry" -> async(result) {
                readEntry(call.argument<String>("path")!!, call.argument<String>("name")!!)
            }
            "extractEntry" -> async(result) {
                extractEntry(call.argument<String>("path")!!, call.argument<String>("name")!!)
            }
            "rootAvailable" -> async(result) { Shell.hasRoot() }
            "rootAction" -> async(result) {
                val (ok, msg) = Shell.packageAction(call.argument<String>("package")!!, call.argument<String>("action")!!)
                mapOf("ok" to ok, "message" to msg)
            }
            "rootInstall" -> async(result) {
                val (ok, msg) = Shell.installApk(call.argument<String>("path")!!)
                mapOf("code" to (if (ok) 0 else 1), "message" to msg)
            }
            "uninstallForResult" -> uninstallForResult(call.argument<String>("package")!!, result)
            "pickFile" -> pickFile(result)
            "install" -> install(call.argument<String>("path")!!, result)
            else -> result.notImplemented()
        }
    }

    /** Exécute [block] hors du thread principal et renvoie le résultat sur le thread principal. */
    private fun async(result: MethodChannel.Result, block: () -> Any?) {
        io.execute {
            try {
                val r = block()
                main.post { result.success(r) }
            } catch (e: Throwable) {
                main.post { result.error("native_error", e.message ?: e.toString(), null) }
            }
        }
    }

    // ------------------------------------------------------------------ liste & détails

    @Suppress("DEPRECATION")
    private fun getApps(): List<Map<String, Any?>> {
        val pm = packageManager
        val out = ArrayList<Map<String, Any?>>()
        for (pi in pm.getInstalledPackages(0)) {
            val ai = pi.applicationInfo ?: continue
            val system = (ai.flags and ApplicationInfo.FLAG_SYSTEM) != 0
            out.add(
                mapOf(
                    "name" to pm.getApplicationLabel(ai).toString(),
                    "package" to pi.packageName,
                    "version" to (pi.versionName ?: ""),
                    "code" to versionCode(pi),
                    "system" to system,
                    "enabled" to ai.enabled,
                    "size" to (File(ai.sourceDir).length()),
                    "first" to pi.firstInstallTime,
                    "last" to pi.lastUpdateTime,
                )
            )
        }
        return out
    }

    @Suppress("DEPRECATION")
    private fun versionCode(pi: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= 28) pi.longVersionCode else pi.versionCode.toLong()

    private fun getIcon(pkg: String): ByteArray? {
        iconCache.get(pkg)?.let { return it }
        return try {
            val d = packageManager.getApplicationIcon(pkg)
            val png = drawableToPng(d, 112)
            iconCache.put(pkg, png)
            png
        } catch (e: Exception) {
            null
        }
    }

    private fun drawableToPng(d: Drawable, size: Int): ByteArray {
        val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        d.setBounds(0, 0, size, size)
        d.draw(c)
        val bos = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.PNG, 100, bos)
        bmp.recycle()
        return bos.toByteArray()
    }

    @Suppress("DEPRECATION")
    private fun getDetails(pkg: String): Map<String, Any?> {
        val pm = packageManager
        var flags = PackageManager.GET_PERMISSIONS or PackageManager.GET_ACTIVITIES or
            PackageManager.GET_SERVICES or PackageManager.GET_RECEIVERS or PackageManager.GET_PROVIDERS
        flags = flags or if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES
        else PackageManager.GET_SIGNATURES

        val pi: PackageInfo = try {
            pm.getPackageInfo(pkg, flags)
        } catch (e: Exception) {
            // très grosses applications : on se rabat sur les permissions + signature
            pm.getPackageInfo(pkg, PackageManager.GET_PERMISSIONS or
                if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES
                else PackageManager.GET_SIGNATURES)
        }
        val ai = pi.applicationInfo ?: throw IllegalStateException("not found")

        val perms = ArrayList<Map<String, Any?>>()
        pi.requestedPermissions?.forEachIndexed { i, p ->
            val granted = pi.requestedPermissionsFlags?.getOrNull(i)?.let {
                (it and PackageInfo.REQUESTED_PERMISSION_GRANTED) != 0
            } ?: false
            perms.add(mapOf("name" to p, "granted" to granted))
        }

        val sigs = try {
            if (Build.VERSION.SDK_INT >= 28) pi.signingInfo?.apkContentsSigners else pi.signatures
        } catch (e: Exception) { null }
        val cert = try { sigs?.firstOrNull()?.let { Cert.info(it) } } catch (e: Exception) { null }

        val installer = try {
            if (Build.VERSION.SDK_INT >= 30) pm.getInstallSourceInfo(pkg).installingPackageName
            else pm.getInstallerPackageName(pkg)
        } catch (e: Exception) { null }

        return mapOf(
            "permissions" to perms,
            "activities" to (pi.activities?.map { it.name } ?: emptyList<String>()),
            "services" to (pi.services?.map { it.name } ?: emptyList<String>()),
            "receivers" to (pi.receivers?.map { it.name } ?: emptyList<String>()),
            "providers" to (pi.providers?.map { it.name } ?: emptyList<String>()),
            "sourceDir" to ai.sourceDir,
            "dataDir" to ai.dataDir,
            "nativeLibDir" to ai.nativeLibraryDir,
            "splits" to (ai.splitSourceDirs?.toList() ?: emptyList<String>()),
            "minSdk" to (if (Build.VERSION.SDK_INT >= 24) ai.minSdkVersion else 0),
            "targetSdk" to ai.targetSdkVersion,
            "uid" to ai.uid,
            "installer" to installer,
            "signed" to (sigs?.isNotEmpty() == true),
            "signerCount" to (sigs?.size ?: 0),
            "cert" to cert,
            "schemes" to Cert.schemes(ai.sourceDir),
        )
    }

    // ------------------------------------------------------------------ inspection d'un fichier APK / bundle

    @Suppress("DEPRECATION")
    private fun inspectFile(path: String): Map<String, Any?> {
        val pm = packageManager
        var apkPath = path
        if (!path.endsWith(".apk", ignoreCase = true)) {
            // bundle : on extrait l'APK de base dans le cache
            val tmp = File(cacheDir, "inspect.apk")
            var found = false
            ZipFile(path).use { z ->
                val entries = z.entries().toList().filter { !it.isDirectory && it.name.endsWith(".apk", true) }
                val e = entries.firstOrNull { it.name.substringAfterLast('/').equals("base.apk", true) }
                    ?: entries.firstOrNull { !it.name.substringAfterLast('/').startsWith("config.", true) }
                    ?: entries.firstOrNull()
                if (e != null) {
                    z.getInputStream(e).use { ins -> FileOutputStream(tmp).use { ins.copyTo(it) } }
                    found = true
                }
            }
            if (!found) throw IllegalArgumentException("no_apk")
            apkPath = tmp.absolutePath
        }
        val flags = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES
        else PackageManager.GET_SIGNATURES
        val pi = pm.getPackageArchiveInfo(apkPath, flags) ?: throw IllegalArgumentException("invalid_apk")
        val ai = pi.applicationInfo
        ai?.sourceDir = apkPath
        ai?.publicSourceDir = apkPath
        val sigs = try {
            if (Build.VERSION.SDK_INT >= 28) pi.signingInfo?.apkContentsSigners else pi.signatures
        } catch (e: Exception) { null }
        val cert = try { sigs?.firstOrNull()?.let { Cert.info(it) } } catch (e: Exception) { null }
        val label = try { ai?.loadLabel(pm)?.toString() } catch (e: Exception) { null }
        val installed = try { pm.getPackageInfo(pi.packageName, 0); true } catch (e: Exception) { false }
        return mapOf(
            "name" to (label ?: pi.packageName),
            "package" to pi.packageName,
            "version" to (pi.versionName ?: ""),
            "code" to versionCode(pi),
            "minSdk" to (if (Build.VERSION.SDK_INT >= 24) (ai?.minSdkVersion ?: 0) else 0),
            "targetSdk" to (ai?.targetSdkVersion ?: 0),
            "installed" to installed,
            "signed" to (sigs?.isNotEmpty() == true),
            "cert" to cert,
            "schemes" to Cert.schemes(apkPath),
            "apkPath" to apkPath,
        )
    }

    // ------------------------------------------------------------------ explorateur d'APK

    private fun listApk(path: String): List<Map<String, Any?>> {
        val out = ArrayList<Map<String, Any?>>()
        ZipFile(path).use { z ->
            val en = z.entries()
            while (en.hasMoreElements()) {
                val e = en.nextElement()
                out.add(mapOf("name" to e.name, "size" to e.size, "csize" to e.compressedSize, "dir" to e.isDirectory))
            }
        }
        return out
    }

    private fun readUpTo(ins: InputStream, max: Int): ByteArray {
        val bos = ByteArrayOutputStream()
        val buf = ByteArray(16 * 1024)
        while (bos.size() < max) {
            val n = ins.read(buf, 0, minOf(buf.size, max - bos.size()))
            if (n < 0) break
            bos.write(buf, 0, n)
        }
        return bos.toByteArray()
    }

    private fun readEntry(path: String, name: String): Map<String, Any?> {
        val imageExt = setOf("png", "jpg", "jpeg", "webp", "gif", "bmp")
        val binExt = setOf("dex", "arsc", "so", "ogg", "mp3", "zip", "jar", "ttf", "otf", "bin", "dat")
        val ext = name.substringAfterLast('.', "").lowercase()
        val textLimit = 600 * 1024
        return ZipFile(path).use { z ->
            val e = z.getEntry(name) ?: throw java.io.FileNotFoundException(name)
            val size = e.size
            if (ext in imageExt && size in 1L..(8L * 1024 * 1024)) {
                val img = z.getInputStream(e).use { readUpTo(it, 8 * 1024 * 1024) }
                mapOf("kind" to "image", "size" to size, "bytes" to img)
            } else {
                val bytes = z.getInputStream(e).use { readUpTo(it, if (ext == "xml") 4 * 1024 * 1024 else textLimit + 1) }
                if (Axml.isAxml(bytes)) {
                    try {
                        mapOf("kind" to "text", "size" to size, "text" to Axml.decode(bytes), "truncated" to false)
                    } catch (ex: Exception) {
                        mapOf("kind" to "binary", "size" to size, "hex" to hexDump(bytes, 512))
                    }
                } else {
                    val head = bytes.copyOf(minOf(bytes.size, 2048))
                    val looksText = ext !in binExt && head.none { it == 0.toByte() }
                    if (looksText) {
                        val truncated = bytes.size > textLimit
                        val shown = if (truncated) bytes.copyOf(textLimit) else bytes
                        mapOf("kind" to "text", "size" to size, "text" to String(shown, Charsets.UTF_8), "truncated" to truncated)
                    } else {
                        mapOf("kind" to "binary", "size" to size, "hex" to hexDump(bytes, 512))
                    }
                }
            }
        }
    }

    private fun hexDump(b: ByteArray, max: Int): String {
        val n = minOf(b.size, max)
        val sb = StringBuilder()
        var i = 0
        while (i < n) {
            sb.append("%08x  ".format(i))
            val line = StringBuilder()
            for (k in 0 until 16) {
                if (i + k < n) {
                    val v = b[i + k].toInt() and 0xff
                    sb.append("%02x ".format(v))
                    line.append(if (v in 32..126) v.toChar() else '.')
                } else sb.append("   ")
            }
            sb.append(" ").append(line).append('\n')
            i += 16
        }
        return sb.toString()
    }

    private fun extractEntry(path: String, name: String): String {
        val flat = File(path).nameWithoutExtension.take(30) + "_" + name.replace('/', '_')
        val (os, where) = openOutput(flat, "application/octet-stream")
        ZipFile(path).use { z ->
            val e = z.getEntry(name) ?: throw java.io.FileNotFoundException(name)
            os.use { out -> z.getInputStream(e).use { it.copyTo(out) } }
        }
        finishOutput(where)
        return where.second
    }

    // ------------------------------------------------------------------ export

    private fun exportApp(pkg: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 29 &&
            checkSelfPermission(android.Manifest.permission.WRITE_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(arrayOf(android.Manifest.permission.WRITE_EXTERNAL_STORAGE), storageRequest)
            result.error("permission", "storage_permission_requested", null)
            return
        }
        async(result) {
            val pm = packageManager
            val ai = pm.getApplicationInfo(pkg, 0)
            val label = pm.getApplicationLabel(ai).toString().replace(Regex("[^A-Za-z0-9._-]+"), "_")
            @Suppress("DEPRECATION")
            val ver = (pm.getPackageInfo(pkg, 0).versionName ?: "").replace(Regex("[^A-Za-z0-9._-]+"), "_")
            val base = "${label}_$ver"
            val splits = ai.splitSourceDirs?.toList() ?: emptyList()

            if (splits.isEmpty()) {
                val (os, where) = openOutput("$base.apk", "application/vnd.android.package-archive")
                os.use { out -> FileInputStream(ai.sourceDir).use { it.copyTo(out) } }
                finishOutput(where)
                where.second
            } else {
                val (os, where) = openOutput("$base.apks", "application/zip")
                ZipOutputStream(os.buffered()).use { zip ->
                    for (path in listOf(ai.sourceDir) + splits) {
                        val f = File(path)
                        zip.putNextEntry(ZipEntry(if (path == ai.sourceDir) "base.apk" else f.name))
                        FileInputStream(f).use { it.copyTo(zip) }
                        zip.closeEntry()
                    }
                }
                finishOutput(where)
                where.second
            }
        }
    }

    private fun openOutput(name: String, mime: String): Pair<OutputStream, Pair<Uri?, String>> {
        if (Build.VERSION.SDK_INT >= 29) {
            val cv = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                put(MediaStore.MediaColumns.MIME_TYPE, mime)
                put(MediaStore.MediaColumns.RELATIVE_PATH, "Download/Bomoko Package")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, cv)
                ?: throw java.io.IOException("MediaStore insert failed")
            val os = contentResolver.openOutputStream(uri) ?: throw java.io.IOException("open failed")
            return Pair(os, Pair(uri, "Download/Bomoko Package/$name"))
        }
        @Suppress("DEPRECATION")
        val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS), "Bomoko Package")
        dir.mkdirs()
        val f = File(dir, name)
        return Pair(FileOutputStream(f), Pair(null, "Download/Bomoko Package/$name"))
    }

    private fun finishOutput(where: Pair<Uri?, String>) {
        val uri = where.first ?: return
        val cv = ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }
        contentResolver.update(uri, cv, null, null)
    }

    private fun uninstallForResult(pkg: String, result: MethodChannel.Result) {
        if (uninstallResult != null) { result.error("busy", "uninstall in progress", null); return }
        uninstallResult = result
        val i = Intent(Intent.ACTION_DELETE, Uri.parse("package:$pkg")).putExtra(Intent.EXTRA_RETURN_RESULT, true)
        @Suppress("DEPRECATION")
        startActivityForResult(i, uninstallRequest)
    }

    // ------------------------------------------------------------------ sélection de fichier

    private fun pickFile(result: MethodChannel.Result) {
        if (pickResult != null) { result.error("busy", "picker already open", null); return }
        pickResult = result
        val i = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
        }
        @Suppress("DEPRECATION")
        startActivityForResult(i, pickRequest)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == uninstallRequest) {
            val r = uninstallResult
            uninstallResult = null
            r?.success(resultCode == Activity.RESULT_OK)
            return
        }
        if (requestCode != pickRequest) return
        val res = pickResult ?: return
        pickResult = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) { res.success(null); return }
        io.execute {
            try {
                var name = "package.apk"
                contentResolver.query(uri, null, null, null, null)?.use { c ->
                    val idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0 && c.moveToFirst()) name = c.getString(idx) ?: name
                }
                val dir = File(cacheDir, "pick")
                dir.deleteRecursively(); dir.mkdirs()
                val target = File(dir, name.replace('/', '_'))
                contentResolver.openInputStream(uri)?.use { ins ->
                    FileOutputStream(target).use { ins.copyTo(it) }
                } ?: throw java.io.IOException("cannot open")
                main.post { res.success(mapOf("path" to target.absolutePath, "name" to name, "size" to target.length())) }
            } catch (e: Throwable) {
                main.post { res.error("pick_error", e.message, null) }
            }
        }
    }

    // ------------------------------------------------------------------ installation

    private fun install(path: String, result: MethodChannel.Result) {
        io.execute {
            var sessionId = -1
            try {
                val installer = packageManager.packageInstaller
                val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
                sessionId = installer.createSession(params)
                val session = installer.openSession(sessionId)
                var count = 0
                try {
                    val file = File(path)
                    if (file.name.endsWith(".apk", ignoreCase = true)) {
                        FileInputStream(file).use { writeApk(session, "base.apk", it, file.length()); count++ }
                    } else {
                        ZipInputStream(FileInputStream(file).buffered()).use { zip ->
                            var e = zip.nextEntry
                            while (e != null) {
                                if (!e.isDirectory && e.name.endsWith(".apk", ignoreCase = true)) {
                                    val entryName = e.name.substringAfterLast('/')
                                    writeApk(session, "${count}_$entryName", zip, -1L)
                                    count++
                                }
                                zip.closeEntry()
                                e = zip.nextEntry
                            }
                        }
                    }
                    if (count == 0) throw IllegalArgumentException("no_apk")

                    InstallReceiver.pending[sessionId] = result
                    val intent = Intent(this, InstallReceiver::class.java)
                    var flags = PendingIntent.FLAG_UPDATE_CURRENT
                    if (Build.VERSION.SDK_INT >= 31) flags = flags or PendingIntent.FLAG_MUTABLE
                    val pi = PendingIntent.getBroadcast(this, sessionId, intent, flags)
                    session.commit(pi.intentSender)
                } finally {
                    session.close()
                }
            } catch (e: Throwable) {
                if (sessionId >= 0) {
                    InstallReceiver.pending.remove(sessionId)
                    try { packageManager.packageInstaller.abandonSession(sessionId) } catch (_: Exception) {}
                }
                val msg = e.message ?: e.toString()
                main.post { result.success(mapOf("code" to 4, "message" to msg)) }
            }
        }
    }

    private fun writeApk(session: PackageInstaller.Session, name: String, input: InputStream, size: Long) {
        session.openWrite(name, 0, size).use { out ->
            input.copyTo(out, 64 * 1024)
            session.fsync(out)
        }
    }
}

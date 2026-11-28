package com.bomoko.bomoko_package

import android.content.pm.Signature
import java.io.ByteArrayInputStream
import java.io.RandomAccessFile
import java.security.MessageDigest
import java.security.cert.CertificateFactory
import java.security.cert.X509Certificate
import java.util.zip.ZipFile
import javax.security.auth.x500.X500Principal

/** Lecture des certificats de signature et des schémas de signature d'un APK. */
object Cert {

    private fun hex(b: ByteArray) = b.joinToString(":") { "%02X".format(it) }
    private fun digest(alg: String, data: ByteArray) = hex(MessageDigest.getInstance(alg).digest(data))

    /** "CN=Android Debug,O=Android,C=US" -> {CN: ..., O: ..., C: ...} */
    fun parseDn(dn: String): Map<String, String> {
        val out = LinkedHashMap<String, String>()
        for (part in dn.split(Regex("(?<!\\\\),"))) {
            val i = part.indexOf('=')
            if (i <= 0) continue
            out[part.substring(0, i).trim().uppercase()] =
                part.substring(i + 1).replace("\\,", ",").replace("\\\"", "\"").trim()
        }
        return out
    }

    fun info(sig: Signature): Map<String, Any?> {
        val bytes = sig.toByteArray()
        val c = CertificateFactory.getInstance("X.509")
            .generateCertificate(ByteArrayInputStream(bytes)) as X509Certificate
        val subject = c.subjectX500Principal.getName(X500Principal.RFC2253)
        val issuer = c.issuerX500Principal.getName(X500Principal.RFC2253)
        val now = System.currentTimeMillis()
        return mapOf(
            "subject" to parseDn(subject),
            "issuer" to parseDn(issuer),
            "selfSigned" to (subject == issuer),
            "notBefore" to c.notBefore.time,
            "notAfter" to c.notAfter.time,
            "expired" to (now > c.notAfter.time),
            "notYetValid" to (now < c.notBefore.time),
            "serial" to c.serialNumber.toString(16).uppercase(),
            "algorithm" to c.sigAlgName,
            "version" to c.version,
            "sha1" to digest("SHA-1", bytes),
            "sha256" to digest("SHA-256", bytes),
            "md5" to digest("MD5", bytes),
        )
    }

    private fun le32(b: ByteArray, o: Int): Long =
        (b[o].toLong() and 0xff) or ((b[o + 1].toLong() and 0xff) shl 8) or
            ((b[o + 2].toLong() and 0xff) shl 16) or ((b[o + 3].toLong() and 0xff) shl 24)

    private fun le64(b: ByteArray, o: Int): Long = le32(b, o) or (le32(b, o + 4) shl 32)

    /** Détecte les schémas de signature présents : v1 (JAR), v2, v3, v3.1. */
    fun schemes(path: String): List<String> {
        val out = ArrayList<String>()
        try {
            ZipFile(path).use { z ->
                val en = z.entries()
                while (en.hasMoreElements()) {
                    val n = en.nextElement().name.uppercase()
                    if (n.startsWith("META-INF/") && (n.endsWith(".RSA") || n.endsWith(".DSA") || n.endsWith(".EC"))) {
                        out.add("v1"); break
                    }
                }
            }
        } catch (_: Exception) {
        }
        try {
            RandomAccessFile(path, "r").use { f ->
                val len = f.length()
                val tail = minOf(len, 65557L).toInt()
                val buf = ByteArray(tail)
                f.seek(len - tail)
                f.readFully(buf)
                var eocd = -1
                for (i in tail - 22 downTo 0) {
                    if (buf[i] == 0x50.toByte() && buf[i + 1] == 0x4b.toByte() &&
                        buf[i + 2] == 0x05.toByte() && buf[i + 3] == 0x06.toByte()
                    ) { eocd = i; break }
                }
                if (eocd < 0) return@use
                val cd = le32(buf, eocd + 16)
                if (cd < 32) return@use
                val footer = ByteArray(24)
                f.seek(cd - 24)
                f.readFully(footer)
                if (String(footer, 8, 16, Charsets.ISO_8859_1) != "APK Sig Block 42") return@use
                val size = le64(footer, 0)
                val start = cd - size - 8
                var pos = start + 8
                val end = cd - 24
                while (pos + 12 <= end) {
                    val hdr = ByteArray(12)
                    f.seek(pos)
                    f.readFully(hdr)
                    val pairLen = le64(hdr, 0)
                    when (le32(hdr, 8)) {
                        0x7109871aL -> out.add("v2")
                        0xf05368c0L -> out.add("v3")
                        0x1b93ad61L -> out.add("v3.1")
                    }
                    if (pairLen <= 0) break
                    pos += 8 + pairLen
                }
            }
        } catch (_: Exception) {
        }
        return out
    }
}

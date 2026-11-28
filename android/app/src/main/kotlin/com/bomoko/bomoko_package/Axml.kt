package com.bomoko.bomoko_package

import java.nio.ByteBuffer
import java.nio.ByteOrder

/** Décodeur minimal de XML binaire Android (AndroidManifest.xml, les XML de res/) vers du texte. */
object Axml {

    fun isAxml(b: ByteArray): Boolean =
        b.size > 8 && b[0] == 3.toByte() && b[1] == 0.toByte() && b[2] == 8.toByte() && b[3] == 0.toByte()

    private fun esc(s: String) = s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;")

    fun decode(data: ByteArray): String {
        val bb = ByteBuffer.wrap(data).order(ByteOrder.LITTLE_ENDIAN)
        var strings: List<String> = emptyList()
        var resMap = IntArray(0)
        val prefixes = LinkedHashMap<String, String>() // uri -> prefix
        val pendingNs = ArrayList<Pair<String, String>>()
        val sb = StringBuilder("<?xml version=\"1.0\" encoding=\"utf-8\"?>\n")
        var depth = 0

        fun str(i: Int): String = if (i >= 0 && i < strings.size) strings[i] else ""

        fun attrName(nsIdx: Int, nameIdx: Int): String {
            var name = str(nameIdx)
            if (name.isEmpty() && nameIdx >= 0 && nameIdx < resMap.size) name = "attr_0x%08x".format(resMap[nameIdx])
            val prefix = if (nsIdx >= 0) prefixes[str(nsIdx)] else null
            return if (!prefix.isNullOrEmpty()) "$prefix:$name" else name
        }

        fun value(type: Int, d: Int): String = when (type) {
            0x03 -> str(d)
            0x01 -> "@0x%08x".format(d)
            0x02 -> "?0x%08x".format(d)
            0x10 -> d.toString()
            0x11 -> "0x%x".format(d)
            0x12 -> if (d != 0) "true" else "false"
            0x04 -> java.lang.Float.intBitsToFloat(d).toString()
            0x1c, 0x1d, 0x1e, 0x1f -> "#%08x".format(d)
            else -> "0x%x".format(d)
        }

        bb.position(8)
        while (bb.remaining() >= 8) {
            val start = bb.position()
            val type = bb.short.toInt() and 0xffff
            bb.short // headerSize
            val size = bb.int
            if (size <= 0 || start + size > data.size) break
            when (type) {
                0x0001 -> strings = readStringPool(bb, start)
                0x0180 -> {
                    val n = (size - 8) / 4
                    resMap = IntArray(n) { bb.int }
                }
                0x0100 -> {
                    bb.int; bb.int
                    val prefix = bb.int
                    val uri = bb.int
                    prefixes[str(uri)] = str(prefix)
                    pendingNs.add(Pair(str(prefix), str(uri)))
                }
                0x0102 -> {
                    bb.int; bb.int // line, comment
                    val ns = bb.int
                    val name = bb.int
                    val attrStart = bb.short.toInt() and 0xffff
                    val attrSize = bb.short.toInt() and 0xffff
                    val attrCount = bb.short.toInt() and 0xffff
                    val indent = "    ".repeat(depth)
                    sb.append(indent).append('<').append(
                        (if (ns >= 0 && prefixes[str(ns)]?.isNotEmpty() == true) prefixes[str(ns)] + ":" else "") + str(name)
                    )
                    for ((p, u) in pendingNs) sb.append("\n").append(indent).append("    xmlns:").append(p).append("=\"").append(esc(u)).append('"')
                    pendingNs.clear()
                    val base = start + 16 + attrStart
                    for (i in 0 until attrCount) {
                        val o = base + i * attrSize
                        val aNs = bb.getInt(o)
                        val aName = bb.getInt(o + 4)
                        val aType = bb.get(o + 15).toInt() and 0xff
                        val aData = bb.getInt(o + 16)
                        sb.append("\n").append(indent).append("    ")
                            .append(attrName(aNs, aName)).append("=\"").append(esc(value(aType, aData))).append('"')
                    }
                    sb.append(">\n")
                    depth++
                }
                0x0103 -> {
                    depth = maxOf(0, depth - 1)
                    bb.int; bb.int
                    val ns = bb.int
                    val name = bb.int
                    val p = if (ns >= 0) prefixes[str(ns)] else null
                    sb.append("    ".repeat(depth)).append("</")
                        .append(if (!p.isNullOrEmpty()) "$p:" else "").append(str(name)).append(">\n")
                }
                0x0104 -> {
                    bb.int; bb.int
                    val t = bb.int
                    val s = str(t).trim()
                    if (s.isNotEmpty()) sb.append("    ".repeat(depth)).append(esc(s)).append('\n')
                }
            }
            bb.position(start + size)
        }
        return sb.toString()
    }

    private fun readStringPool(bb: ByteBuffer, start: Int): List<String> {
        val count = bb.getInt(start + 8)
        val flags = bb.getInt(start + 16)
        val stringsStart = bb.getInt(start + 20)
        val headerSize = bb.getShort(start + 2).toInt() and 0xffff
        val utf8 = (flags and 0x100) != 0
        val out = ArrayList<String>(count)
        for (i in 0 until count) {
            val off = start + stringsStart + bb.getInt(start + headerSize + i * 4)
            try {
                if (utf8) {
                    var p = off
                    var u16 = bb.get(p).toInt() and 0xff
                    p += if (u16 and 0x80 != 0) 2 else 1
                    var len = bb.get(p).toInt() and 0xff
                    p += 1
                    if (len and 0x80 != 0) {
                        len = ((len and 0x7f) shl 8) or (bb.get(p).toInt() and 0xff)
                        p += 1
                    }
                    val bytes = ByteArray(len)
                    for (k in 0 until len) bytes[k] = bb.get(p + k)
                    out.add(String(bytes, Charsets.UTF_8))
                } else {
                    var p = off
                    var len = bb.getShort(p).toInt() and 0xffff
                    p += 2
                    if (len and 0x8000 != 0) {
                        len = ((len and 0x7fff) shl 16) or (bb.getShort(p).toInt() and 0xffff)
                        p += 2
                    }
                    val chars = CharArray(len) { k -> bb.getShort(p + k * 2).toInt().toChar() }
                    out.add(String(chars))
                }
            } catch (e: Exception) {
                out.add("")
            }
        }
        return out
    }
}

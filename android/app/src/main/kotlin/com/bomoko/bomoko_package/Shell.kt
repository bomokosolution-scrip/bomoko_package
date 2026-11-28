package com.bomoko.bomoko_package

/** Exécution de commandes via `su` (mode root). */
object Shell {

    private val pkgRegex = Regex("^[A-Za-z0-9_.]+$")

    fun quote(s: String) = "'" + s.replace("'", "'\\''") + "'"

    fun su(cmd: String): Pair<Int, String> {
        val p = ProcessBuilder("su", "-c", cmd).redirectErrorStream(true).start()
        val out = p.inputStream.bufferedReader().readText().trim()
        val code = p.waitFor()
        return Pair(code, out)
    }

    fun hasRoot(): Boolean = try {
        val (c, o) = su("id")
        c == 0 && o.contains("uid=0")
    } catch (e: Exception) {
        false
    }

    /** Actions : uninstall, disable, enable, clear, stop. */
    fun packageAction(pkg: String, action: String): Pair<Boolean, String> {
        if (!pkgRegex.matches(pkg)) return Pair(false, "invalid package")
        val cmd = when (action) {
            "uninstall" -> "pm uninstall $pkg"
            "disable" -> "pm disable-user --user 0 $pkg"
            "enable" -> "pm enable $pkg"
            "clear" -> "pm clear $pkg"
            "stop" -> "am force-stop $pkg"
            else -> return Pair(false, "unknown action")
        }
        return try {
            val (c, o) = su(cmd)
            Pair(c == 0 && !o.contains("Failure", ignoreCase = true), o)
        } catch (e: Exception) {
            Pair(false, e.message ?: "root error")
        }
    }

    fun installApk(path: String): Pair<Boolean, String> = try {
        val (c, o) = su("pm install -r ${quote(path)}")
        Pair(c == 0 && o.contains("Success"), o)
    } catch (e: Exception) {
        Pair(false, e.message ?: "root error")
    }
}

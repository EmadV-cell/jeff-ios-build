package ir.jefflab.app.sandbox

import java.io.File
import java.nio.file.Files
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * [T-android-session-private-mounts] Per-session `/var/jeff` directories go
 * only into the owning shell's argv; the global mount table never holds them.
 *
 * The regression this guards: every shell build wrote its session's dirs into
 * the process-global PRootKernel.bindMounts, so the last session to run a
 * command decided what `/var/jeff/workspace` meant for the terminal and for
 * every path lookup without a session.
 */
class SessionIsolationTest {

    private val filesDir: File = Files.createTempDirectory("jefflab-files").toFile()

    @After
    fun cleanUp() {
        filesDir.deleteRecursively()
        for (sub in SessionMounts.SESSION_SUBDIRS) PRootKernel.bindMounts.remove("/var/jeff/$sub")
    }

    // ── SessionMounts ─────────────────────────────────────────────────────

    @Test
    fun `a session gets its own four dirs plus the four global ones, all created`() {
        val built = SessionMounts.build(filesDir, "A")
        assertEquals(emptyList<String>(), built.skipped)
        for (sub in SessionMounts.SESSION_SUBDIRS) {
            val host = File(built.mounts.getValue("/var/jeff/$sub"))
            assertEquals(File(filesDir, "jefflab-sessions/A/$sub").absolutePath, host.absolutePath)
            assertTrue("$sub must exist before it is bound", host.isDirectory)
        }
        for (sub in SessionMounts.GLOBAL_SUBDIRS) {
            assertEquals(File(filesDir, "jefflab-global/$sub").absolutePath, built.mounts["/var/jeff/$sub"])
        }
    }

    @Test
    fun `two sessions never share a per-session dir, and do share the global ones`() {
        val a = SessionMounts.build(filesDir, "A").mounts
        val b = SessionMounts.build(filesDir, "B").mounts
        for (sub in SessionMounts.SESSION_SUBDIRS) {
            assertNotEquals("/var/jeff/$sub", a["/var/jeff/$sub"], b["/var/jeff/$sub"])
        }
        for (sub in SessionMounts.GLOBAL_SUBDIRS) {
            assertEquals(a["/var/jeff/$sub"], b["/var/jeff/$sub"])
        }
    }

    @Test
    fun `building mounts leaves the global table without per-session entries`() {
        SessionMounts.build(filesDir, "A")
        SessionMounts.build(filesDir, "B")
        assertTrue(PRootKernel.bindMounts.keys.none { PRootKernel.isPerSessionPath(it) })
    }

    @Test
    fun `a shell with no session gets the global dirs only`() {
        val built = SessionMounts.build(filesDir, null)
        assertTrue(built.mounts.keys.none { PRootKernel.isPerSessionPath(it) })
        assertEquals(SessionMounts.GLOBAL_SUBDIRS.map { "/var/jeff/$it" }, built.mounts.keys.toList())
    }

    @Test
    fun `a dir that cannot be created is skipped and reported, not bound`() {
        // A regular file where the directory should be makes mkdirs fail.
        File(filesDir, "jefflab-sessions/A").mkdirs()
        File(filesDir, "jefflab-sessions/A/workspace").writeText("not a directory")
        val built = SessionMounts.build(filesDir, "A")
        assertEquals(listOf("/var/jeff/workspace"), built.skipped)
        assertFalse(built.mounts.containsKey("/var/jeff/workspace"))
        assertTrue("the others are still bound", built.mounts.containsKey("/var/jeff/attachments"))
    }

    @Test
    fun `external mounts pass through unchanged`() {
        val ext = File(filesDir, "sd/photos").apply { mkdirs() }
        val built = SessionMounts.build(filesDir, "A", listOf("/var/jeff/mounts/photos" to ext.absolutePath))
        assertEquals(ext.absolutePath, built.mounts["/var/jeff/mounts/photos"])
    }

    @Test
    fun `argv pairs are -b host colon guest in bind order`() {
        val args = SessionMounts.toProotArgs(linkedMapOf("/var/jeff/workspace" to "/h/ws", "/var/jeff/shared" to "/h/sh"))
        assertEquals(listOf("-b", "/h/ws:/var/jeff/workspace", "-b", "/h/sh:/var/jeff/shared"), args)
    }

    // ── PRootKernel global table ──────────────────────────────────────────

    @Test
    fun `the global table refuses per-session mounts and accepts global ones`() {
        PRootKernel.addBindMount("/var/jeff/workspace", "/h/ws")
        PRootKernel.addBindMount("/var/jeff/attachments/sub", "/h/at")
        assertNull(PRootKernel.bindMounts["/var/jeff/workspace"])
        assertNull(PRootKernel.bindMounts["/var/jeff/attachments/sub"])
        PRootKernel.addBindMount("/var/jeff/test-global-probe", "/h/g")
        assertEquals("/h/g", PRootKernel.bindMounts.remove("/var/jeff/test-global-probe"))
    }

    @Test
    fun `per-session path classification`() {
        for (p in listOf("/var/jeff/workspace", "/var/jeff/attachments/a.png", "/var/jeff/offloads/x", "/var/jeff/browser/s.jpg")) {
            assertTrue(p, PRootKernel.isPerSessionPath(p))
        }
        for (p in listOf("/var/jeff/shared/a", "/var/jeff/memory", "/var/jeff/mounts/x", "/var/jeff/workspace2", "/root/workspace")) {
            assertFalse(p, PRootKernel.isPerSessionPath(p))
        }
    }

    @Test
    fun `a lookup with no session gets the legacy most-recent-session answer, explicitly`() {
        PRootKernel.noteLegacySession(filesDir, "B")
        val before = PRootKernel.legacyResolveCount
        val f = PRootKernel.resolveHostPath("/var/jeff/attachments/cat.png")
        assertEquals(File(filesDir, "jefflab-sessions/B/attachments/cat.png").absolutePath, f?.absolutePath)
        assertEquals(before + 1, PRootKernel.legacyResolveCount)
        // A session-aware lookup is unaffected by the hint.
        val scoped = SessionMounts.sessionDir(filesDir, "A", "attachments")
        assertEquals(File(filesDir, "jefflab-sessions/A/attachments").absolutePath, scoped.absolutePath)
    }

    // ── Wiring ────────────────────────────────────────────────────────────

    private fun src(path: String) = File("src/main/java/ir/jefflab/app/$path").readText()

    @Test
    fun `the coordinator builds private mounts and no longer writes the global table`() {
        val coord = src("sandbox/ExecutionCoordinator.kt")
        assertFalse(coord.contains("PRootKernel.addBindMount("))
        assertTrue(coord.contains("SessionMounts.forContext(appContext, sessionId)"))
        // Both shell types take their -b argv from the private map only.
        assertTrue(src("sandbox/PersistentShell.kt").contains("for ((linuxPath, hostPath) in sessionBindMounts)"))
        assertTrue(src("sandbox/FreshProcessShell.kt").contains("for ((linuxPath, hostPath) in sessionBindMounts)"))
    }

    @Test
    fun `the terminal mounts its chat's dirs and says which files it sees`() {
        val term = src("sandbox/TerminalSession.kt")
        assertTrue(term.contains("buildInteractiveCommand(sessionId)"))
        assertTrue(term.contains("_outputBytes.emit(banner(sessionId).toByteArray())"))
        assertTrue(term.contains("Global terminal — not tied to any chat"))
    }
}

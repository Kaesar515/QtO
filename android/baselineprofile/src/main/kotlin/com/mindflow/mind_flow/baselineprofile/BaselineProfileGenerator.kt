package com.mindflow.mind_flow.baselineprofile

import androidx.benchmark.macro.MacrobenchmarkScope
import androidx.benchmark.macro.junit4.BaselineProfileRule
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.uiautomator.By
import androidx.test.uiautomator.Until
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

private const val PACKAGE_NAME = "com.mindflow.mind_flow"
private const val WAIT_TIMEOUT_MS = 8_000L
private const val BOTTOM_NAV_SLOTS = 5

@RunWith(AndroidJUnit4::class)
class BaselineProfileGenerator {
    @get:Rule
    val baselineProfileRule = BaselineProfileRule()

    @Test
    fun generateBaselineProfile() = baselineProfileRule.collect(
        packageName = PACKAGE_NAME,
        includeInStartupProfile = true,
    ) {
        pressHome()
        startActivityAndWait()
        waitForNotesReady()
        scrollNotesSurface()
        createAndSaveNote()
        switchAcrossPrimaryTabs()
        openSettingsFromNotes()
    }
}

private fun MacrobenchmarkScope.waitForNotesReady() {
    device.wait(Until.hasObject(By.textContains("NOTES")), WAIT_TIMEOUT_MS)
    device.waitForIdle()
}

private fun MacrobenchmarkScope.scrollNotesSurface() {
    repeat(2) {
        swipeVertically(startRatio = 0.76, endRatio = 0.28)
        device.waitForIdle()
    }
    repeat(2) {
        swipeVertically(startRatio = 0.30, endRatio = 0.72)
        device.waitForIdle()
    }
}

private fun MacrobenchmarkScope.createAndSaveNote() {
    device.click(ratioX = 0.88, ratioY = 0.84)
    device.wait(Until.hasObject(By.clazz("android.widget.EditText")), WAIT_TIMEOUT_MS)

    val inputs = device.findObjects(By.clazz("android.widget.EditText"))
    if (inputs.isNotEmpty()) {
        inputs.first().text = "Baseline profile note"
    }
    if (inputs.size > 1) {
        inputs.last().text = "Baseline profile note body for startup and save coverage."
    }

    device.waitForIdle()
    device.click(ratioX = 0.08, ratioY = 0.08)
    device.waitForIdle()
}

private fun MacrobenchmarkScope.switchAcrossPrimaryTabs() {
    tapBottomNavSlot(0)
    tapBottomNavSlot(1)
    tapBottomNavSlot(3)
    tapBottomNavSlot(4)
    tapBottomNavSlot(2)
}

private fun MacrobenchmarkScope.openSettingsFromNotes() {
    device.click(ratioX = 0.93, ratioY = 0.08)
    device.wait(Until.hasObject(By.text("Settings")), WAIT_TIMEOUT_MS)
    device.findObject(By.text("Settings"))?.click()
    device.waitForIdle()
    device.pressBack()
    device.waitForIdle()
}

private fun MacrobenchmarkScope.tapBottomNavSlot(index: Int) {
    val slotWidth = device.displayWidth / BOTTOM_NAV_SLOTS.toDouble()
    val x = ((index + 0.5) * slotWidth).toInt()
    val y = (device.displayHeight * 0.965).toInt()
    device.click(x, y)
    device.waitForIdle()
}

private fun MacrobenchmarkScope.swipeVertically(
    startRatio: Double,
    endRatio: Double,
    xRatio: Double = 0.5,
    steps: Int = 18,
) {
    val x = (device.displayWidth * xRatio).toInt()
    val startY = (device.displayHeight * startRatio).toInt()
    val endY = (device.displayHeight * endRatio).toInt()
    device.swipe(x, startY, x, endY, steps)
}

private fun androidx.test.uiautomator.UiDevice.click(
    ratioX: Double,
    ratioY: Double,
) {
    click(
        (displayWidth * ratioX).toInt(),
        (displayHeight * ratioY).toInt(),
    )
}

package com.doubley.nextbrain

import android.app.Activity
import android.app.ActivityManager
import android.content.Context
import android.os.Build
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * The strict exam hall's pinned screen (D-2492; Dart: lib/features/exams/proctor/screen_pin.dart).
 *
 * `startLockTask()` on an app that is not a device owner is Android's "screen pinning": the system asks the student
 * once ("Pin this app?"), then Home, Recents and the notification shade do nothing until the app unpins (or the
 * student holds Back + Recents, which Android always allows — the app then sees `paused` and the exam's leave rule
 * counts it). On a managed device whose owner allow-listed this package it is the full lock task mode, no question.
 *
 *   start   → true when the request was made (the system may still be asking)
 *   stop    → true when the app had pinned itself and now unpinned
 *   state   → "none" | "pinned" | "locked"
 *
 * MainActivity registers it in configureFlutterEngine.
 */
class ExamPinChannel private constructor(private val activity: Activity, messenger: BinaryMessenger) {

    companion object {
        private const val TAG = "ExamPin"
        const val CHANNEL = "com.doubley.nextbrain/exam_pin"

        fun register(activity: Activity, messenger: BinaryMessenger): ExamPinChannel = ExamPinChannel(activity, messenger)
    }

    private var startedHere = false

    init {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "start" -> {
                        if (state() == "none") activity.startLockTask()
                        startedHere = true
                        result.success(true)
                    }
                    "stop" -> {
                        val was = startedHere && state() != "none"
                        if (startedHere) {
                            try { activity.stopLockTask() } catch (e: Exception) { Log.w(TAG, "stopLockTask: $e") }
                        }
                        startedHere = false
                        result.success(was)
                    }
                    "state" -> result.success(state())
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                // an activity that is not in front, or a policy that refuses: the exam goes on, the leave rule stands
                Log.w(TAG, "${call.method}: $e")
                result.success(false)
            }
        }
    }

    private fun state(): String {
        val am = activity.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager ?: return "none"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            return when (am.lockTaskModeState) {
                ActivityManager.LOCK_TASK_MODE_PINNED -> "pinned"
                ActivityManager.LOCK_TASK_MODE_LOCKED -> "locked"
                else -> "none"
            }
        }
        @Suppress("DEPRECATION")
        return if (am.isInLockTaskMode) "pinned" else "none"
    }
}

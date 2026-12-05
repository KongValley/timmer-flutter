package com.kongvalley.sportcheckin

import android.Manifest
import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject

/**
 * Bridges active workout countdown and shuttle-loop states onto Xiaomi HyperOS Super Island
 * (Focus Notification `param_v2` / `param_island`) and Android 16 Promoted Ongoing Live Updates.
 */
class HyperIslandController(private val context: Context) {

    private val notificationManager: NotificationManager? =
        context.getSystemService(NotificationManager::class.java)

    private var lastHasPromotableCharacteristics: Boolean = false
    private var lastMiuiFocusAttached: Boolean = false
    private var lastPhaseSignature: String? = null

    private val appBadgeIcon: Icon by lazy {
        createBadgeIcon(isShuttle = false, isPaused = false)
    }

    private val shuttleBadgeIcon: Icon by lazy {
        createBadgeIcon(isShuttle = true, isPaused = false)
    }

    private val pausedBadgeIcon: Icon by lazy {
        createBadgeIcon(isShuttle = false, isPaused = true)
    }

    fun getCapabilities(): Map<String, Any?> {
        val isXiaomi = isXiaomiDevice()
        val protocolVersion = getFocusProtocolVersion()
        val featureIsland = getBooleanSystemProperty("persist.sys.feature.island", false)
        val canShowFocus = if (isXiaomi) hasFocusPermission() else false
        val canPostPromoted = if (Build.VERSION.SDK_INT >= 36) {
            notificationManager?.canPostPromotedNotifications() ?: false
        } else {
            false
        }
        val hasPostNotifications = hasPostNotificationsPermission()
        val hyperOsVersion = getStringSystemProperty("ro.mi.os.version.name")
        val isSupported = (isXiaomi && (protocolVersion > 0 || featureIsland)) || canPostPromoted

        return mapOf(
            "isXiaomi" to isXiaomi,
            "isSupported" to isSupported,
            "androidSdk" to Build.VERSION.SDK_INT,
            "hyperOsVersion" to hyperOsVersion,
            "focusProtocolVersion" to protocolVersion,
            "isIslandFeatureEnabled" to featureIsland,
            "canShowFocus" to canShowFocus,
            "canPostPromoted" to canPostPromoted,
            "hasPostNotificationsPermission" to hasPostNotifications,
            "lastHasPromotableCharacteristics" to lastHasPromotableCharacteristics,
            "lastMiuiFocusAttached" to lastMiuiFocusAttached,
        )
    }

    fun hasPostNotificationsPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        return context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
    }

    fun openNotificationSettings() {
        val packageName = context.packageName
        if (Build.VERSION.SDK_INT >= 36) {
            val promoIntent = Intent("android.settings.APP_NOTIFICATION_PROMOTION_SETTINGS").apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (promoIntent.resolveActivity(context.packageManager) != null) {
                context.startActivity(promoIntent)
                return
            }
        }
        val settingsIntent = Intent().apply {
            action = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Settings.ACTION_APP_NOTIFICATION_SETTINGS
            } else {
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            } else {
                data = Uri.fromParts("package", packageName, null)
            }
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(settingsIntent)
    }

    fun syncState(args: Map<String, Any?>): Map<String, Any?> {
        val manager = notificationManager ?: return mapOf("posted" to false)
        val enabled = (args["enabled"] as? Boolean) ?: true
        val state = (args["state"] as? String) ?: "idle"

        if (!enabled || state == "idle" || !hasPostNotificationsPermission()) {
            cancelLiveNotification()
            lastPhaseSignature = null
            return mapOf(
                "posted" to false,
                "hasPromotableCharacteristics" to false,
                "miuiFocusAttached" to false,
            )
        }

        ensureNotificationChannel(manager)

        if (state == "completed") {
            val title = (args["title"] as? String).orEmpty().ifBlank { "运动打卡" }
            val completedNotification = buildCompletedNotification(title)
            manager.notify(LIVE_NOTIFICATION_ID, completedNotification)
            lastPhaseSignature = null
            lastHasPromotableCharacteristics = false
            lastMiuiFocusAttached = false
            return mapOf(
                "posted" to true,
                "hasPromotableCharacteristics" to false,
                "miuiFocusAttached" to false,
            )
        }

        val isRunning = state == "running"
        val isPaused = state == "paused"
        val isShuttle = (args["isShuttle"] as? Boolean) ?: false
        val isQuickRest = (args["isQuickRest"] as? Boolean) ?: false
        val canCompleteEarly = (args["canCompleteEarly"] as? Boolean) ?: false
        val title = (args["title"] as? String).orEmpty().ifBlank { "运动倒计时" }
        val note = (args["note"] as? String).orEmpty()
        val activePhaseTitle = (args["activePhaseTitle"] as? String).orEmpty()
        val nextPhaseTitle = (args["nextPhaseTitle"] as? String).orEmpty()
        val nextPhaseDurationSeconds = (args["nextPhaseDurationSeconds"] as? Number)?.toInt() ?: 0
        val currentRound = (args["currentRound"] as? Number)?.toInt() ?: 1
        val shuttleLoopCount = (args["shuttleLoopCount"] as? Number)?.toInt() ?: 0
        val plannedSeconds = ((args["plannedSeconds"] as? Number)?.toInt() ?: 60).coerceAtLeast(1)
        val remainingMs = ((args["remainingMs"] as? Number)?.toLong() ?: (plannedSeconds * 1000L))
            .coerceAtLeast(0L)
        val targetEndEpochMs = (args["targetEndEpochMs"] as? Number)?.toLong() ?: 0L
        val totalElapsedSeconds = ((args["totalElapsedSeconds"] as? Number)?.toInt() ?: 0)
            .coerceAtLeast(0)
        val stepIndex = (args["currentStepIndex"] as? Number)?.toInt() ?: 0
        val stepCount = (args["stepCount"] as? Number)?.toInt() ?: 0
        val stepDurations = (args["stepDurationsSeconds"] as? List<*>)
            ?.mapNotNull { (it as? Number)?.toInt()?.coerceAtLeast(1) }
            .orEmpty()
        val progressRatio = ((args["progress"] as? Number)?.toDouble() ?: 0.0).coerceIn(0.0, 1.0)
        val elapsedPhaseRatio = (1.0 - progressRatio).coerceIn(0.0, 1.0)
        val segmentLengths = if (isShuttle && stepCount >= 2) {
            allocateSegmentLengths(stepCount, stepDurations)
        } else {
            listOf(100)
        }
        val safeStepIndex = stepIndex.coerceIn(0, (segmentLengths.size - 1).coerceAtLeast(0))
        val progressPercent = if (isShuttle && segmentLengths.size >= 2) {
            val completedLen = segmentLengths.take(safeStepIndex).sum()
            val currentLen = segmentLengths[safeStepIndex]
            (completedLen + elapsedPhaseRatio * currentLen).toInt().coerceIn(0, 100)
        } else {
            (elapsedPhaseRatio * 100.0).toInt().coerceIn(0, 100)
        }

        val phaseSignature = "$state|$isShuttle|$title|$activePhaseTitle|$currentRound|$stepIndex"
        val shouldFloat = lastPhaseSignature != phaseSignature && isRunning
        lastPhaseSignature = phaseSignature

        val displayTitle = when {
            isQuickRest -> "组间休息"
            isShuttle && activePhaseTitle.isNotBlank() -> {
                if (shuttleLoopCount > 0) {
                    "$activePhaseTitle · 第 $currentRound/$shuttleLoopCount 轮"
                } else {
                    "$activePhaseTitle · 第 $currentRound 轮"
                }
            }
            else -> title
        }

        val remainingFormatted = formatCountdown((remainingMs / 1000.0).let { kotlin.math.ceil(it).toInt() })
        val contentLine = when {
            isPaused -> "已暂停 · 剩余 $remainingFormatted"
            isShuttle && nextPhaseTitle.isNotBlank() -> {
                val nextHuman = formatHumanDuration(nextPhaseDurationSeconds)
                val elapsedHuman = if (totalElapsedSeconds > 0) {
                    " · 累计 ${formatHumanDuration(totalElapsedSeconds)}"
                } else {
                    ""
                }
                "下一段：$nextPhaseTitle $nextHuman$elapsedHuman"
            }
            note.isNotBlank() -> note
            else -> "目标 ${formatHumanDuration(plannedSeconds)}"
        }

        val rawChipText = when {
            isQuickRest -> "休息"
            isPaused -> "已暂停"
            isShuttle && activePhaseTitle.isNotBlank() -> activePhaseTitle
            else -> title
        }
        val shortChipText = formatChipText(rawChipText)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        val launchIntent = createLaunchAppPendingIntent()
        val activeIcon = when {
            isPaused -> pausedBadgeIcon
            isShuttle -> shuttleBadgeIcon
            else -> appBadgeIcon
        }

        builder
            .setSmallIcon(R.drawable.ic_stat_timer)
            .setLargeIcon(activeIcon)
            .setColor(PRIMARY_BLUE)
            .setContentTitle(displayTitle)
            .setContentText(contentLine)
            .setContentIntent(launchIntent)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_PROGRESS)

        if (isRunning && targetEndEpochMs > System.currentTimeMillis()) {
            builder
                .setShowWhen(true)
                .setWhen(targetEndEpochMs)
                .setUsesChronometer(true)
                .setChronometerCountDown(true)
        } else {
            builder
                .setShowWhen(false)
                .setUsesChronometer(false)
                .setChronometerCountDown(false)
        }

        val toggleTitle = if (isRunning) "暂停" else "继续"
        val toggleIntent = createActionPendingIntent(
            action = if (isRunning) TimerNotificationReceiver.ACTION_PAUSE else TimerNotificationReceiver.ACTION_RESUME,
            requestCode = if (isRunning) 101 else 102,
        )
        builder.addAction(
            Notification.Action.Builder(
                Icon.createWithResource(context, android.R.drawable.ic_media_pause),
                toggleTitle,
                toggleIntent,
            ).build()
        )

        val nextIntent = if (isShuttle) {
            createActionPendingIntent(TimerNotificationReceiver.ACTION_NEXT_STEP, 103)
        } else {
            null
        }
        if (nextIntent != null) {
            builder.addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(context, android.R.drawable.ic_media_next),
                    "下一阶段",
                    nextIntent,
                ).build()
            )
        }

        val finishIntent = if (canCompleteEarly) {
            createActionPendingIntent(TimerNotificationReceiver.ACTION_FINISH, 104)
        } else {
            null
        }
        if (finishIntent != null) {
            builder.addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(context, android.R.drawable.checkbox_on_background),
                    "完成打卡",
                    finishIntent,
                ).build()
            )
        }

        if (Build.VERSION.SDK_INT >= 36) {
            builder
                .addExtras(Bundle().apply { putBoolean("android.requestPromotedOngoing", true) })
                .setShortCriticalText(shortChipText)
                .setStyle(buildProgressStyle(progressPercent, isShuttle, safeStepIndex, segmentLengths))
        }

        val protocolVersion = getFocusProtocolVersion()
        val islandSupported = isXiaomiDevice() &&
            (protocolVersion > 0 || getBooleanSystemProperty("persist.sys.feature.island", false))
        var miuiAttached = false

        if (islandSupported) {
            val picsBundle = Bundle().apply {
                putParcelable("miui.focus.pic_app", activeIcon)
            }
            val actionsBundle = Bundle().apply {
                putParcelable(
                    "miui.focus.action_toggle",
                    Notification.Action.Builder(activeIcon, toggleTitle, toggleIntent).build(),
                )
                if (nextIntent != null) {
                    putParcelable(
                        "miui.focus.action_next",
                        Notification.Action.Builder(activeIcon, "下一阶段", nextIntent).build(),
                    )
                }
                if (finishIntent != null) {
                    putParcelable(
                        "miui.focus.action_finish",
                        Notification.Action.Builder(activeIcon, "完成打卡", finishIntent).build(),
                    )
                }
            }
            val focusJson = buildFocusParamJson(
                protocolVersion = protocolVersion.coerceAtLeast(1),
                shouldFloat = shouldFloat,
                isRunning = isRunning,
                isPaused = isPaused,
                isShuttle = isShuttle,
                title = title,
                activePhaseTitle = activePhaseTitle.ifBlank { title },
                nextPhaseTitle = nextPhaseTitle,
                currentRound = currentRound,
                shuttleLoopCount = shuttleLoopCount,
                contentLine = contentLine,
                remainingFormatted = remainingFormatted,
                plannedMs = plannedSeconds * 1000L,
                targetEndEpochMs = targetEndEpochMs,
                progressPercent = progressPercent,
                toggleTitle = toggleTitle,
                hasNextAction = nextIntent != null,
                hasFinishAction = finishIntent != null,
            )

            val focusExtras = Bundle().apply {
                putString("miui.focus.param", focusJson)
                putBundle("miui.focus.pics", picsBundle)
                putBundle("miui.focus.actions", actionsBundle)
            }
            builder.addExtras(focusExtras)
            miuiAttached = true
        }

        val notification = builder.build()
        val hasPromotable = if (Build.VERSION.SDK_INT >= 36) {
            notification.hasPromotableCharacteristics()
        } else {
            false
        }
        lastHasPromotableCharacteristics = hasPromotable
        lastMiuiFocusAttached = miuiAttached

        Log.d(
            TAG,
            "syncState: state=$state hasPromotable=$hasPromotable miuiAttached=$miuiAttached " +
                "canShowFocus=${if (isXiaomiDevice()) hasFocusPermission() else false}",
        )

        manager.notify(LIVE_NOTIFICATION_ID, notification)

        return mapOf(
            "posted" to true,
            "hasPromotableCharacteristics" to hasPromotable,
            "miuiFocusAttached" to miuiAttached,
        )
    }

    fun cancelLiveNotification() {
        notificationManager?.cancel(LIVE_NOTIFICATION_ID)
    }

    private fun allocateSegmentLengths(stepCount: Int, durations: List<Int>): List<Int> {
        val weights = if (durations.size == stepCount) {
            durations.map { it.coerceAtLeast(1) }
        } else {
            List(stepCount) { 1 }
        }
        val totalWeight = weights.sum().coerceAtLeast(stepCount)
        val lengths = IntArray(stepCount) { i ->
            ((weights[i] * 100) / totalWeight).coerceAtLeast(1)
        }
        var diff = 100 - lengths.sum()
        var idx = 0
        while (diff > 0) {
            lengths[idx % stepCount]++
            diff--
            idx++
        }
        while (diff < 0) {
            val pos = idx % stepCount
            if (lengths[pos] > 1) {
                lengths[pos]--
                diff++
            }
            idx++
        }
        return lengths.toList()
    }

    @SuppressLint("NewApi")
    private fun buildProgressStyle(
        progressPercent: Int,
        isShuttle: Boolean,
        stepIndex: Int,
        segmentLengths: List<Int>,
    ): Notification.ProgressStyle {
        val style = Notification.ProgressStyle()
            .setStyledByProgress(true)
            .setProgress(progressPercent)

        if (isShuttle && segmentLengths.size >= 2) {
            val segments = segmentLengths.mapIndexed { index, len ->
                val segColor = when {
                    index < stepIndex -> COMPLETED_SEGMENT_BLUE
                    index == stepIndex -> PRIMARY_BLUE
                    else -> MUTED_SEGMENT_BLUE
                }
                Notification.ProgressStyle.Segment(len).setColor(segColor)
            }
            style.setProgressSegments(segments)
        } else {
            style.setProgressSegments(
                listOf(Notification.ProgressStyle.Segment(100).setColor(PRIMARY_BLUE)),
            )
        }
        return style
    }

    private fun buildCompletedNotification(title: String): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            builder.setTimeoutAfter(5000L)
        }
        return builder
            .setSmallIcon(R.drawable.ic_stat_timer)
            .setLargeIcon(appBadgeIcon)
            .setColor(SECONDARY_TEAL)
            .setContentTitle("打卡完成 · $title")
            .setContentText("点击返回查看本次运动记录")
            .setContentIntent(createLaunchAppPendingIntent())
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .build()
    }

    private fun buildFocusParamJson(
        protocolVersion: Int,
        shouldFloat: Boolean,
        isRunning: Boolean,
        isPaused: Boolean,
        isShuttle: Boolean,
        title: String,
        activePhaseTitle: String,
        nextPhaseTitle: String,
        currentRound: Int,
        shuttleLoopCount: Int,
        contentLine: String,
        remainingFormatted: String,
        plannedMs: Long,
        targetEndEpochMs: Long,
        progressPercent: Int,
        toggleTitle: String,
        hasNextAction: Boolean,
        hasFinishAction: Boolean,
    ): String {
        val nowMs = System.currentTimeMillis()
        val roundLabel = if (shuttleLoopCount > 0) {
            "第$currentRound/${shuttleLoopCount}轮"
        } else {
            "第${currentRound}轮"
        }

        val leftTextInfo = JSONObject().apply {
            put("title", if (isShuttle) activePhaseTitle else title)
            put(
                "content",
                when {
                    isPaused -> "已暂停"
                    isShuttle && nextPhaseTitle.isNotBlank() -> "$roundLabel · 下段$nextPhaseTitle"
                    isShuttle -> roundLabel
                    else -> "训练中"
                },
            )
            put("showHighlightColor", false)
            put("narrowFont", true)
        }

        val imageTextInfoLeft = JSONObject().apply {
            put("type", 1)
            put(
                "picInfo",
                JSONObject().apply {
                    put("type", 1)
                    put("pic", "miui.focus.pic_app")
                },
            )
            put("textInfo", leftTextInfo)
        }

        val sameWidthDigitInfo = JSONObject().apply {
            if (isRunning && targetEndEpochMs > nowMs) {
                put(
                    "timerInfo",
                    JSONObject().apply {
                        put("timerType", -1)
                        put("timerWhen", targetEndEpochMs)
                        put("timerTotal", plannedMs)
                        put("timerSystemCurrent", nowMs)
                    },
                )
            } else {
                put("content", remainingFormatted)
            }
            put("showHighlightColor", true)
            put("turnAnim", false)
        }

        val smallIslandArea = JSONObject().apply {
            put(
                "combinePicInfo",
                JSONObject().apply {
                    put(
                        "picInfo",
                        JSONObject().apply {
                            put("type", 1)
                            put("pic", "miui.focus.pic_app")
                        },
                    )
                    put(
                        "progressInfo",
                        JSONObject().apply {
                            put("progress", progressPercent)
                            put("colorReach", "#1D63EB")
                            put("colorUnReach", "#4D1D63EB")
                            put("isCCW", false)
                        },
                    )
                },
            )
        }

        val bigIslandArea = JSONObject().apply {
            put("imageTextInfoLeft", imageTextInfoLeft)
            put("sameWidthDigitInfo", sameWidthDigitInfo)
        }

        val paramIsland = JSONObject().apply {
            put("islandProperty", 1)
            put("islandPriority", 2)
            put("dismissIsland", false)
            put("needCloseAnimation", true)
            put("highlightColor", "#1D63EB")
            put("smallIslandArea", smallIslandArea)
            put("bigIslandArea", bigIslandArea)
        }

        val fullActions = JSONArray().apply {
            put(
                JSONObject().apply {
                    put("type", 2)
                    put("action", "miui.focus.action_toggle")
                    put("actionTitle", toggleTitle)
                    put("actionIntentType", 2)
                    put("actionBgColor", "#1D63EB")
                },
            )
            if (hasNextAction) {
                put(
                    JSONObject().apply {
                        put("type", 2)
                        put("action", "miui.focus.action_next")
                        put("actionTitle", "下一阶段")
                        put("actionIntentType", 2)
                        put("actionBgColor", "#0277BD")
                    },
                )
            }
            if (hasFinishAction) {
                put(
                    JSONObject().apply {
                        put("type", 2)
                        put("action", "miui.focus.action_finish")
                        put("actionTitle", "完成打卡")
                        put("actionIntentType", 2)
                        put("actionBgColor", "#4E6D96")
                    },
                )
            }
        }

        val baseInfo = JSONObject().apply {
            put("type", 2)
            put("title", if (isShuttle) "$activePhaseTitle ($roundLabel)" else title)
            if (isShuttle) {
                put("subTitle", title)
            } else {
                put("subTitle", if (isPaused) "已暂停" else "训练中")
            }
            if (isShuttle && nextPhaseTitle.isNotBlank()) {
                put("specialTitle", "下段 $nextPhaseTitle")
                put("colorSpecialTitle", "#FFFFFF")
                put("colorSpecialBg", "#1D63EB")
            }
            put("content", contentLine)
            put("picFunction", "miui.focus.pic_app")
            put("colorTitle", "#1D63EB")
            put("colorTitleDark", "#60A5FA")
        }

        val progressInfo = JSONObject().apply {
            put("progress", progressPercent)
            put("colorProgress", "#1D63EB")
            put("colorProgressEnd", "#0277BD")
        }

        val paramV2 = JSONObject().apply {
            put("protocol", protocolVersion)
            put("business", "timmer_workout")
            put("scene", "timer")
            put("updatable", true)
            put("ticker", if (isShuttle) activePhaseTitle else title)
            put("enableFloat", shouldFloat)
            put("islandFirstFloat", shouldFloat)
            put("isShowNotification", true)
            put("reopen", true)
            put("timeout", 43_200_000L)
            put("baseInfo", baseInfo)
            put("progressInfo", progressInfo)
            put("param_island", paramIsland)
            put("actions", fullActions)
        }

        return JSONObject().apply {
            put("param_v2", paramV2)
            put("scene", "timer")
            put("isShowNotification", true)
        }.toString()
    }

    private fun ensureNotificationChannel(manager: NotificationManager) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val existing = manager.getNotificationChannel(CHANNEL_ID)
        if (existing != null && existing.importance >= NotificationManager.IMPORTANCE_DEFAULT) {
            return
        }
        val channel = NotificationChannel(
            CHANNEL_ID,
            "运动实况与小米超级岛",
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "用于在状态栏实况与小米超级岛展示当前倒计时与往返训练阶段"
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    private fun createLaunchAppPendingIntent(): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return PendingIntent.getActivity(
            context,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun createActionPendingIntent(action: String, requestCode: Int): PendingIntent {
        val intent = Intent(context, TimerNotificationReceiver::class.java).apply {
            this.action = action
        }
        return PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun createBadgeIcon(isShuttle: Boolean, isPaused: Boolean): Icon {
        val size = 96
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)

        val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f,
                0f,
                size.toFloat(),
                size.toFloat(),
                if (isPaused) 0xFF4E6D96.toInt() else 0xFF1D63EB.toInt(),
                if (isPaused) 0xFF334E73.toInt() else 0xFF0277BD.toInt(),
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawRoundRect(RectF(0f, 0f, size.toFloat(), size.toFloat()), 28f, 28f, bgPaint)

        val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = 0xFFFFFFFF.toInt()
            style = Paint.Style.STROKE
            strokeWidth = 7f
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }

        if (isPaused) {
            val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = 0xFFFFFFFF.toInt() }
            canvas.drawRoundRect(RectF(31f, 27f, 42f, 69f), 4f, 4f, fillPaint)
            canvas.drawRoundRect(RectF(54f, 27f, 65f, 69f), 4f, 4f, fillPaint)
        } else if (isShuttle) {
            canvas.drawArc(RectF(24f, 24f, 72f, 72f), -35f, 125f, false, strokePaint)
            canvas.drawArc(RectF(24f, 24f, 72f, 72f), 145f, 125f, false, strokePaint)
            val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = 0xFFFFFFFF.toInt() }
            canvas.drawCircle(48f, 48f, 6f, fillPaint)
        } else {
            canvas.drawCircle(48f, 51f, 22f, strokePaint)
            canvas.drawLine(41f, 21f, 55f, 21f, strokePaint)
            canvas.drawLine(48f, 51f, 48f, 38f, strokePaint)
            canvas.drawLine(48f, 51f, 58f, 56f, strokePaint)
        }

        return Icon.createWithBitmap(bitmap)
    }

    private fun isXiaomiDevice(): Boolean {
        return Build.MANUFACTURER.equals("Xiaomi", ignoreCase = true) ||
            Build.BRAND.equals("Xiaomi", ignoreCase = true) ||
            Build.BRAND.equals("Redmi", ignoreCase = true) ||
            Build.BRAND.equals("POCO", ignoreCase = true)
    }

    private fun getFocusProtocolVersion(): Int {
        return try {
            Settings.System.getInt(context.contentResolver, "notification_focus_protocol", 0)
        } catch (_: Exception) {
            0
        }
    }

    private fun hasFocusPermission(): Boolean {
        return try {
            val uri = Uri.parse("content://miui.statusbar.notification.public")
            val extras = Bundle().apply { putString("package", context.packageName) }
            val result = context.contentResolver.call(uri, "canShowFocus", null, extras)
            result?.getBoolean("canShowFocus", false) ?: false
        } catch (_: Exception) {
            false
        }
    }

    @SuppressLint("PrivateApi")
    private fun getBooleanSystemProperty(key: String, defaultValue: Boolean): Boolean {
        return try {
            val clazz = Class.forName("android.os.SystemProperties")
            val method = clazz.getDeclaredMethod("getBoolean", String::class.java, Boolean::class.java)
            method.invoke(null, key, defaultValue) as Boolean
        } catch (_: Exception) {
            defaultValue
        }
    }

    @SuppressLint("PrivateApi")
    private fun getStringSystemProperty(key: String): String {
        return try {
            val clazz = Class.forName("android.os.SystemProperties")
            val method = clazz.getDeclaredMethod("get", String::class.java, String::class.java)
            (method.invoke(null, key, "") as? String).orEmpty()
        } catch (_: Exception) {
            ""
        }
    }

    private fun formatChipText(raw: String): String {
        val cleaned = raw.trim()
        if (cleaned.isEmpty()) return "运动计时"
        val out = StringBuilder()
        var units = 0
        for (ch in cleaned) {
            val w = if (ch.code <= 0x7F) 1 else 2
            if (units + w > 10 || out.length >= 8) break
            out.append(ch)
            units += w
        }
        return out.toString().trim().ifEmpty { cleaned.take(4) }
    }

    private fun formatCountdown(totalSeconds: Int): String {
        val safe = totalSeconds.coerceAtLeast(0)
        val hours = safe / 3600
        val minutes = (safe % 3600) / 60
        val seconds = safe % 60
        return if (hours > 0) {
            "%02d:%02d:%02d".format(hours, minutes, seconds)
        } else {
            "%02d:%02d".format(minutes, seconds)
        }
    }

    private fun formatHumanDuration(totalSeconds: Int): String {
        val safe = totalSeconds.coerceAtLeast(0)
        if (safe == 0) return "0秒"
        val hours = safe / 3600
        val minutes = (safe % 3600) / 60
        val seconds = safe % 60
        return buildString {
            if (hours > 0) append("${hours}小时")
            if (minutes > 0) append("${minutes}分钟")
            if (seconds > 0) append("${seconds}秒")
        }
    }

    companion object {
        private const val TAG = "HyperIslandController"
        private const val CHANNEL_ID = "workout_live_island"
        private const val LIVE_NOTIFICATION_ID = 1024
        private const val PRIMARY_BLUE = 0xFF1D63EB.toInt()
        private const val COMPLETED_SEGMENT_BLUE = 0xFF60A5FA.toInt()
        private const val MUTED_SEGMENT_BLUE = 0xFFBFD7FF.toInt()
        private const val SECONDARY_TEAL = 0xFF0277BD.toInt()
    }
}

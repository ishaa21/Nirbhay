package com.ishaa21.nirbhay

import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.view.animation.AlphaAnimation
import android.view.animation.Animation
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView

/**
 * Dedicated native incoming Fake Call Activity.
 *
 * Presented instantly when a scheduled fake call triggers.
 * Overrides all other applications and displays directly over the lock screen (keyguard)
 * without requiring Flutter engine initialization.
 */
class FakeCallActivity : Activity() {

    companion object {
        const val TAG = "NirbhayFakeCallAct"
    }

    private var callerName: String = "Mom"
    private var callerSubtitle: String = "Mobile"
    private var avatarIndex: Int = 0

    private var isConnected = false
    private var callDurationSeconds = 0
    private var durationTimerHandler = Handler(Looper.getMainLooper())
    private var durationRunnable: Runnable? = null

    private lateinit var statusTextView: TextView
    private lateinit var actionsContainer: LinearLayout
    private lateinit var connectedActionsContainer: LinearLayout

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        configureWindowForLockscreenAndOverlay()

        callerName = intent?.getStringExtra(FakeCallReceiver.EXTRA_CALLER_NAME) ?: "Mom"
        callerSubtitle = intent?.getStringExtra(FakeCallReceiver.EXTRA_CALLER_SUBTITLE) ?: "Mobile"
        avatarIndex = intent?.getIntExtra(FakeCallReceiver.EXTRA_AVATAR_INDEX, 0) ?: 0

        buildProgrammaticUi()
    }

    override fun onNewIntent(intent: Intent?) {
        super.onNewIntent(intent)
        setIntent(intent)
        callerName = intent?.getStringExtra(FakeCallReceiver.EXTRA_CALLER_NAME) ?: callerName
        callerSubtitle = intent?.getStringExtra(FakeCallReceiver.EXTRA_CALLER_SUBTITLE) ?: callerSubtitle
        avatarIndex = intent?.getIntExtra(FakeCallReceiver.EXTRA_AVATAR_INDEX, avatarIndex) ?: avatarIndex
    }

    private fun configureWindowForLockscreenAndOverlay() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
            val keyguardManager = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
            keyguardManager?.requestDismissKeyguard(this, null)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                        WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD or
                        WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        handleDecline()
    }

    private fun handleDecline() {
        FakeCallReceiver.stopRingtone(this)
        FakeCallPreferences.clearScheduledCall(this)
        NirbhayFakeCallPlugin.sendCancelEventToFlutter()
        stopDurationTimer()
        finish()
    }

    private fun handleAccept() {
        FakeCallReceiver.stopRingtone(this)
        FakeCallPreferences.clearScheduledCall(this)
        NirbhayFakeCallPlugin.sendTriggerEventToFlutter(callerName, callerSubtitle, true)

        isConnected = true
        statusTextView.text = "00:00"
        statusTextView.setTextColor(Color.parseColor("#4CAF50"))
        statusTextView.clearAnimation()

        actionsContainer.visibility = View.GONE
        connectedActionsContainer.visibility = View.VISIBLE

        startDurationTimer()
    }

    private fun startDurationTimer() {
        callDurationSeconds = 0
        durationRunnable = object : Runnable {
            override fun run() {
                callDurationSeconds++
                val mins = callDurationSeconds / 60
                val secs = callDurationSeconds % 60
                statusTextView.text = String.format("%02d:%02d", mins, secs)
                durationTimerHandler.postDelayed(this, 1000)
            }
        }
        durationTimerHandler.postDelayed(durationRunnable!!, 1000)
    }

    private fun stopDurationTimer() {
        durationRunnable?.let { durationTimerHandler.removeCallbacks(it) }
        durationRunnable = null
    }

    override fun onDestroy() {
        stopDurationTimer()
        super.onDestroy()
    }

    private fun buildProgrammaticUi() {
        // Root container with deep plum / dark gradient background
        val rootLayout = FrameLayout(this).apply {
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
            val bgGradient = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(Color.parseColor("#1B0B17"), Color.parseColor("#0F050D"))
            )
            background = bgGradient
        }

        val contentLayout = LinearLayout(this).apply {
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(24), dp(60), dp(24), dp(48))
        }

        // 1. Top Call Type Banner
        val callTypeView = TextView(this).apply {
            text = "INCOMING CALL"
            setTextColor(Color.parseColor("#C788B2"))
            textSize = 13f
            typeface = Typeface.DEFAULT_BOLD
            letterSpacing = 0.2f
            gravity = Gravity.CENTER
        }
        contentLayout.addView(callTypeView)

        // 2. Status Label ("Incoming Call..." / Call timer)
        statusTextView = TextView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = dp(6)
                bottomMargin = dp(40)
            }
            text = "Ringing..."
            setTextColor(Color.parseColor("#E0D0DA"))
            textSize = 15f
            gravity = Gravity.CENTER
        }
        val pulseAnimation = AlphaAnimation(0.35f, 1.0f).apply {
            duration = 800
            repeatMode = Animation.REVERSE
            repeatCount = Animation.INFINITE
        }
        statusTextView.startAnimation(pulseAnimation)
        contentLayout.addView(statusTextView)

        // 3. Avatar Container with glowing border
        val avatarSize = dp(120)
        val avatarContainer = FrameLayout(this).apply {
            layoutParams = LinearLayout.LayoutParams(avatarSize, avatarSize).apply {
                bottomMargin = dp(24)
            }
        }

        val avatarColors = intArrayOf(
            Color.parseColor("#301427"),
            Color.parseColor("#C2185B"),
            Color.parseColor("#303F9F"),
            Color.parseColor("#37474F"),
            Color.parseColor("#1565C0"),
            Color.parseColor("#00796B")
        )
        val selectedColor = avatarColors[avatarIndex.coerceIn(0, avatarColors.size - 1)]

        val avatarImageView = ImageView(this).apply {
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
            val initial = if (callerName.isNotBlank()) callerName.take(1).uppercase() else "M"
            setImageBitmap(createAvatarBitmap(avatarSize, selectedColor, initial))
        }
        avatarContainer.addView(avatarImageView)
        contentLayout.addView(avatarContainer)

        // 4. Caller Name
        val nameView = TextView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                bottomMargin = dp(6)
            }
            text = callerName
            setTextColor(Color.WHITE)
            textSize = 28f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        }
        contentLayout.addView(nameView)

        // 5. Caller Subtitle
        val subtitleView = TextView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                bottomMargin = dp(16)
            }
            text = callerSubtitle
            setTextColor(Color.parseColor("#B0A2AA"))
            textSize = 16f
            gravity = Gravity.CENTER
        }
        contentLayout.addView(subtitleView)

        // Spacer pushes actions to bottom
        val spacer = View(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1.0f
            )
        }
        contentLayout.addView(spacer)

        // 6. Incoming Action Buttons (Decline / Accept)
        actionsContainer = LinearLayout(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                bottomMargin = dp(16)
            }
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }

        // Decline Button (Red)
        val declineLayout = createActionButton(
            label = "Decline",
            buttonColor = Color.parseColor("#D32F2F"),
            iconRes = android.R.drawable.ic_menu_close_clear_cancel,
            onClick = { handleDecline() }
        )
        actionsContainer.addView(declineLayout)

        val buttonSpacer = View(this).apply {
            layoutParams = LinearLayout.LayoutParams(dp(64), 1)
        }
        actionsContainer.addView(buttonSpacer)

        // Accept Button (Green)
        val acceptLayout = createActionButton(
            label = "Accept",
            buttonColor = Color.parseColor("#2E7D32"),
            iconRes = android.R.drawable.ic_menu_call,
            onClick = { handleAccept() }
        )
        actionsContainer.addView(acceptLayout)

        contentLayout.addView(actionsContainer)

        // 7. Connected Call Action Container (End Call)
        connectedActionsContainer = LinearLayout(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                bottomMargin = dp(16)
            }
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            visibility = View.GONE
        }

        val endCallLayout = createActionButton(
            label = "End Call",
            buttonColor = Color.parseColor("#D32F2F"),
            iconRes = android.R.drawable.ic_menu_close_clear_cancel,
            onClick = { handleDecline() }
        )
        connectedActionsContainer.addView(endCallLayout)

        contentLayout.addView(connectedActionsContainer)

        rootLayout.addView(contentLayout)
        setContentView(rootLayout)
    }

    private fun createActionButton(
        label: String,
        buttonColor: Int,
        iconRes: Int,
        onClick: () -> Unit
    ): LinearLayout {
        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
        }

        val buttonSize = dp(70)
        val button = FrameLayout(this).apply {
            layoutParams = LinearLayout.LayoutParams(buttonSize, buttonSize).apply {
                bottomMargin = dp(10)
            }
            val bg = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(buttonColor)
            }
            background = bg
            elevation = dp(8).toFloat()
            setOnClickListener { onClick() }
        }

        val icon = ImageView(this).apply {
            layoutParams = FrameLayout.LayoutParams(dp(32), dp(32)).apply {
                gravity = Gravity.CENTER
            }
            setImageResource(iconRes)
            setColorFilter(Color.WHITE)
        }
        button.addView(icon)
        container.addView(button)

        val labelView = TextView(this).apply {
            text = label
            setTextColor(Color.WHITE)
            textSize = 14f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        }
        container.addView(labelView)

        return container
    }

    private fun createAvatarBitmap(size: Int, bgColor: Int, initial: String): Bitmap {
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)

        val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = bgColor
            style = Paint.Style.FILL
        }
        canvas.drawCircle(size / 2f, size / 2f, size / 2f, bgPaint)

        val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#FFD8ED")
            style = Paint.Style.STROKE
            strokeWidth = dp(3).toFloat()
        }
        canvas.drawCircle(size / 2f, size / 2f, (size / 2f) - dp(2), borderPaint)

        val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            textSize = size * 0.42f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            textAlign = Paint.Align.CENTER
        }
        val yPos = (size / 2f) - ((textPaint.descent() + textPaint.ascent()) / 2f)
        canvas.drawText(initial, size / 2f, yPos, textPaint)

        return bitmap
    }

    private fun dp(value: Int): Int {
        return TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value.toFloat(),
            resources.displayMetrics
        ).toInt()
    }
}

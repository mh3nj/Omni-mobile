package com.example.omni.wear

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import android.speech.RecognizerIntent
import android.text.InputType
import android.view.Gravity
import android.view.inputmethod.EditorInfo
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast

/**
 * Watch log screen. Accepts a quick-log command (for example `w 250`,
 * `slp 7.5`) or voice input, then queues it through the Wearable Data Layer.
 */
class WearLogActivity : Activity() {
    private lateinit var input: EditText
    private val voiceRequest = 41
    private var submitting = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val scroll = ScrollView(this).apply { setBackgroundColor(Color.BLACK) }
        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(24, 24, 24, 24)
        }
        val title = TextView(this).apply {
            text = getString(R.string.log_title)
            setTextColor(Color.WHITE)
            textSize = 18f
        }
        input = EditText(this).apply {
            hint = getString(R.string.log_hint)
            setHintTextColor(Color.LTGRAY)
            setTextColor(Color.WHITE)
            inputType = InputType.TYPE_CLASS_TEXT
            imeOptions = EditorInfo.IME_ACTION_DONE
            setSingleLine(true)
        }
        input.setOnEditorActionListener { _, actionId, _ ->
            if (actionId == EditorInfo.IME_ACTION_DONE) {
                submit()
                true
            } else {
                false
            }
        }
        val logButton = Button(this).apply {
            text = getString(R.string.log_button)
            setOnClickListener { submit() }
        }
        val voiceButton = Button(this).apply {
            text = getString(R.string.voice_button)
            setOnClickListener { startVoice() }
        }
        val waterButton = Button(this).apply {
            text = getString(R.string.water_preset)
            setOnClickListener { enqueue(WearLogPresets.WATER) }
        }
        val caffeineButton = Button(this).apply {
            text = getString(R.string.caffeine_preset)
            setOnClickListener { enqueue(WearLogPresets.CAFFEINE) }
        }
        column.addView(title)
        column.addView(input)
        column.addView(logButton)
        column.addView(voiceButton)
        column.addView(waterButton)
        column.addView(caffeineButton)
        scroll.addView(column)
        setContentView(scroll)
    }

    private fun submit() {
        val cmd = input.text.toString().trim()
        if (cmd.isEmpty() || submitting) return
        submitting = true
        input.setText("")
        Thread {
            val ok = WearQueue.enqueue(applicationContext, cmd)
            runOnUiThread {
                submitting = false
                if (!ok) input.setText(cmd)
                Toast.makeText(
                    applicationContext,
                    if (ok) getString(R.string.queued, cmd) else getString(R.string.queue_failed),
                    Toast.LENGTH_SHORT,
                ).show()
            }
        }.start()
    }

    private fun enqueue(cmd: String) {
        Thread {
            val ok = WearQueue.enqueue(applicationContext, cmd)
            runOnUiThread {
                Toast.makeText(
                    applicationContext,
                    if (ok) getString(R.string.queued, cmd) else getString(R.string.queue_failed),
                    Toast.LENGTH_SHORT,
                ).show()
            }
        }.start()
    }

    @Deprecated("Uses the platform RecognizerIntent on Wear OS")
    private fun startVoice() {
        try {
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                .putExtra(RecognizerIntent.EXTRA_PROMPT, getString(R.string.voice_button))
            @Suppress("DEPRECATION")
            startActivityForResult(intent, voiceRequest)
        } catch (_: Exception) {
            Toast.makeText(this, R.string.voice_unavailable, Toast.LENGTH_SHORT).show()
        }
    }

    @Deprecated("Handles the platform RecognizerIntent result")
    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != voiceRequest) return
        val spoken = data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()?.trim().orEmpty()
        if (resultCode != RESULT_OK || spoken.isEmpty()) {
            Toast.makeText(this, R.string.voice_not_understood, Toast.LENGTH_SHORT).show()
            return
        }
        val cmd = WearVoiceMapper.toCommand(spoken)
        input.setText(cmd)
        enqueue(cmd)
    }
}

object WearLogPresets {
    const val WATER = "w 250"
    const val CAFFEINE = "caf 95"
}

/** Maps short spoken phrases to Omni quick-log commands. */
object WearVoiceMapper {
    private val numberRegex = Regex("\\d+(\\.\\d+)?")

    fun toCommand(raw: String): String {
        val text = raw.trim()
        val lower = text.lowercase()
        val number = numberRegex.find(lower)?.value
        return when {
            lower.startsWith("water") && number != null -> "w $number"
            lower.startsWith("sleep") && number != null -> "slp $number"
            (lower.startsWith("weight") || lower.startsWith("weigh")) && number != null -> "wt $number"
            (lower.startsWith("glucose") || lower.startsWith("sugar") || lower.startsWith("blood sugar")) && number != null ->
                "glu $number"
            lower.startsWith("caffeine") && number != null -> "caf $number"
            lower.startsWith("coffee") || lower.startsWith("espresso") -> "caf espresso"
            lower.startsWith("tea") || lower.startsWith("black tea") -> "caf tea"
            lower.startsWith("pill ") || lower.startsWith("medicine ") || lower.startsWith("medication ") ->
                "med " + lower.substringAfter(' ').trim()
            else -> text
        }
    }
}

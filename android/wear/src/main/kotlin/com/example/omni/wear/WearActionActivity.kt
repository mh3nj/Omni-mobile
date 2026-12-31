package com.example.omni.wear

import android.app.Activity
import android.os.Bundle
import android.widget.Toast

/** Handles 1-tap tile presets by queueing the command and closing. */
class WearActionActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val cmd = intent.getStringExtra("cmd")?.trim().orEmpty()
        if (cmd.isEmpty()) {
            finish()
            return
        }
        Thread {
            val ok = WearQueue.enqueue(applicationContext, cmd)
            runOnUiThread {
                val text = if (ok) getString(R.string.queued, cmd) else getString(R.string.queue_failed)
                Toast.makeText(applicationContext, text, Toast.LENGTH_SHORT).show()
                finish()
            }
        }.start()
    }
}

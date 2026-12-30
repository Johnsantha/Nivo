package com.privateagent.private_agent

import android.app.Notification
import android.app.RemoteInput
import android.content.Intent
import android.os.Bundle
import android.util.Log
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

/** Watches one chosen chat and replies through its notification Reply button. */
object AutoChat {
    private val apps = setOf(
        "com.zoho.chat", "org.telegram.messenger.web", "com.instagram.android",
        "com.facebook.orca", "org.thoughtcrime.securesms", "com.discord",
        "com.Slack", "com.microsoft.teams", "com.google.android.apps.dynamite",
        "com.whatsapp", "com.whatsapp.w4b", "org.telegram.messenger",
        "com.google.android.apps.messaging", "com.samsung.android.messaging"
    )
    private var target: String? = null
    private var replyAction: Notification.Action? = null
    private var chatKey: String? = null
    private var lastTime = 0L
    private var lastSent = ""
    private val inbox = mutableListOf<String>()
    var service: NotificationListenerService? = null

    @Synchronized fun start(name: String) {
        stop()
        target = name.trim().lowercase()
        lastTime = System.currentTimeMillis()
    }

    @Synchronized fun stop() {
        target = null; replyAction = null; chatKey = null; inbox.clear()
    }

    @Synchronized fun poll(): List<String> = inbox.toList().also { inbox.clear() }

    @Synchronized fun handle(sbn: StatusBarNotification) {
        val wanted = target ?: return
        if (sbn.packageName !in apps) return
        val n = sbn.notification
        if (n.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
        // Cliq can mark a one-to-one chat as a group; the exact title match guards it.
        if (sbn.packageName != "com.zoho.chat" &&
            n.extras.getBoolean(Notification.EXTRA_IS_GROUP_CONVERSATION)) return
        val title = n.extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()
            ?.replace(Regex("\\s*\\(\\d+ (new )?messages?\\)$"), "")?.trim()?.lowercase()
        Log.d("AutoChat", "${sbn.packageName} title='$title' wanted='$wanted' " +
            "replyButton=${n.actions?.any { !it.remoteInputs.isNullOrEmpty() }}")
        if (title != wanted) return
        // Stay with the first app that matched, so two apps never mix.
        if (chatKey != null && chatKey != sbn.packageName) return
        val action = n.actions?.firstOrNull { !it.remoteInputs.isNullOrEmpty() } ?: return
        chatKey = sbn.packageName
        replyAction = action

        @Suppress("DEPRECATION")
        val messages = n.extras.getParcelableArray(Notification.EXTRA_MESSAGES)
        messages?.filterIsInstance<Bundle>()?.forEach {
            val time = it.getLong("time")
            // Entries without a sender are our own replies.
            val theirs = it.get("sender") != null || it.get("sender_person") != null
            val text = it.getCharSequence("text")?.toString()
            if (theirs && time > lastTime && !text.isNullOrBlank() && text.trim() != lastSent) {
                inbox.add(text); lastTime = time
            }
        }
        // Some apps (possibly Zoho Cliq) send only plain notification text.
        if (messages.isNullOrEmpty()) {
            val text = n.extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim()
            if (!text.isNullOrEmpty() && sbn.postTime > lastTime && text != lastSent &&
                !text.startsWith("You:") && !text.startsWith("Me:")) {
                inbox.add(text); lastTime = sbn.postTime
            }
        }
    }

    @Synchronized fun reply(text: String): Boolean {
        val action = replyAction ?: return false
        val context = service ?: return false
        return try {
            val inputs = action.remoteInputs
            val data = Bundle()
            inputs.forEach { data.putCharSequence(it.resultKey, text) }
            val intent = Intent()
            RemoteInput.addResultsToIntent(inputs, intent, data)
            action.actionIntent.send(context, 0, intent)
            lastSent = text.trim()
            true
        } catch (_: Exception) { false }
    }
}

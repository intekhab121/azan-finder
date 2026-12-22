package com.smartmasjid.smart_masjid_network

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class PrayerAlarmBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action == Intent.ACTION_BOOT_COMPLETED || action == Intent.ACTION_MY_PACKAGE_REPLACED) {
            PrayerAlarmReceiver.restoreSavedAlarms(context.applicationContext)
        }
    }
}

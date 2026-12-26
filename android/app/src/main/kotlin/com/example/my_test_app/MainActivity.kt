package com.example.my_test_app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.ContactsContract.CommonDataKinds.Phone
import android.provider.Settings
import android.os.Build
import android.Manifest
import android.app.NotificationManager

class MainActivity : FlutterActivity() {
    private var contactsRequest: MethodChannel.Result? = null
    private var pushRequest: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "sig/contacts").setMethodCallHandler { call, result ->
            when (call.method) {
                "settings" -> {
                    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                    result.success(true)
                }
                "load" -> {
                    if (checkSelfPermission(Manifest.permission.READ_CONTACTS) == PackageManager.PERMISSION_GRANTED) {
                        loadContacts(result)
                    } else if (contactsRequest == null) {
                        contactsRequest = result
                        requestPermissions(arrayOf(Manifest.permission.READ_CONTACTS), 41)
                    } else result.error("busy", null, null)
                }
                else -> result.notImplemented()
            }
        }
        if (!BuildConfig.DEBUG) return
        MethodChannel(messenger, "sig/mock-session").setMethodCallHandler { call, result ->
            val prefs = getSharedPreferences("sig.mock", MODE_PRIVATE)
            when (call.method) {
                "read" -> result.success(prefs.getString("session", null))
                "write" -> {
                    prefs.edit().putString("session", call.arguments as? String).apply()
                    result.success(null)
                }
                "pushStatus" -> result.success(Build.VERSION.SDK_INT < 24 || getSystemService(NotificationManager::class.java).areNotificationsEnabled())
                "push" -> {
                    if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                        if (pushRequest != null) result.success(false)
                        else {
                            pushRequest = result
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 42)
                        }
                    } else result.success(Build.VERSION.SDK_INT < 24 || getSystemService(NotificationManager::class.java).areNotificationsEnabled())
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        if (requestCode == 41) {
            val result = contactsRequest ?: return
            contactsRequest = null
            if (granted) loadContacts(result) else result.error("denied", null, null)
        }
        if (requestCode == 42) {
            pushRequest?.success(granted)
            pushRequest = null
        }
    }

    // 연락처 검색은 기기에서만 수행하고 이름·번호 외의 데이터는 읽지 않습니다.
    private fun loadContacts(result: MethodChannel.Result) {
        Thread {
            try {
                val rows = mutableListOf<Map<String, String>>()
                contentResolver.query(Phone.CONTENT_URI, arrayOf(Phone.DISPLAY_NAME, Phone.NUMBER),
                    null, null, Phone.DISPLAY_NAME + " ASC")?.use { cursor ->
                    while (cursor.moveToNext()) {
                        val phone = cursor.getString(1)?.trim().orEmpty()
                        if (phone.isNotEmpty()) rows.add(mapOf("name" to cursor.getString(0).orEmpty(), "phone" to phone))
                    }
                }
                runOnUiThread { result.success(mapOf("limited" to false, "contacts" to rows)) }
            } catch (_: Exception) {
                runOnUiThread { result.error("read", null, null) }
            }
        }.start()
    }
}

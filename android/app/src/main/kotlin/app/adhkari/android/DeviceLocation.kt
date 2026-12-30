package app.adhkari.android

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The Android side of lib/core/location.dart: one reading of the location with
 * the LocationManager of Android, without Google Play services. Nothing runs in
 * the background.
 */
class DeviceLocation(private val activity: Activity) {
    private val manager = activity.getSystemService(Activity.LOCATION_SERVICE) as LocationManager
    private val handler = Handler(Looper.getMainLooper())
    private val waiting = mutableListOf<MethodChannel.Result>()
    private var listener: LocationListener? = null
    private var best: Location? = null
    private var asking = false

    private val giveUp = Runnable { finish(best, "notFound") }
    private val takeBest = Runnable { finish(best, "notFound") }

    fun onCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "find" -> find(call.argument<Boolean>("ask") == true, result)
            "cancel" -> {
                finish(null, "cancelled")
                result.success(null)
            }
            "permitted" -> result.success(permitted())
            "appSettings" -> {
                open(
                    Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", activity.packageName, null),
                    ),
                )
                result.success(null)
            }
            "locationSettings" -> {
                open(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun open(intent: Intent) {
        if (intent.resolveActivity(activity.packageManager) != null) activity.startActivity(intent)
    }

    private fun granted(permission: String): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            activity.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun permitted(): Boolean =
        granted(Manifest.permission.ACCESS_FINE_LOCATION) ||
            granted(Manifest.permission.ACCESS_COARSE_LOCATION)

    private fun find(ask: Boolean, result: MethodChannel.Result) {
        if (!permitted()) {
            if (!ask || Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
                result.error("denied", null, null)
                return
            }
            waiting.add(result)
            if (!asking) {
                asking = true
                activity.requestPermissions(
                    arrayOf(
                        Manifest.permission.ACCESS_FINE_LOCATION,
                        Manifest.permission.ACCESS_COARSE_LOCATION,
                    ),
                    REQUEST,
                )
            }
            return
        }
        waiting.add(result)
        start()
    }

    /** Answers whether the request was one of this class. */
    fun onPermission(request: Int): Boolean {
        if (request != REQUEST) return false
        asking = false
        if (waiting.isEmpty()) return true
        if (permitted()) {
            start()
        } else {
            // No reason to show any more means Android will not ask again.
            val again = Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && (
                activity.shouldShowRequestPermissionRationale(Manifest.permission.ACCESS_FINE_LOCATION) ||
                    activity.shouldShowRequestPermissionRationale(Manifest.permission.ACCESS_COARSE_LOCATION)
                )
            finish(null, if (again) "denied" else "deniedForever")
        }
        return true
    }

    // Every call is behind permitted(), and each provider is guarded as well.
    @SuppressLint("MissingPermission")
    private fun start() {
        if (listener != null) return
        val on = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            manager.isLocationEnabled
        } else {
            manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER) ||
                manager.isProviderEnabled(LocationManager.GPS_PROVIDER)
        }
        if (!on) {
            finish(null, "off")
            return
        }
        recent()?.let {
            finish(it, "notFound")
            return
        }
        best = null
        val updates = object : LocationListener {
            override fun onLocationChanged(location: Location) = got(location)

            // Android 10 and older call these without a default.
            @Deprecated("Needed before Android 11")
            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}

            override fun onProviderEnabled(provider: String) {}

            override fun onProviderDisabled(provider: String) {}
        }
        listener = updates
        var listening = false
        for (provider in listOf(LocationManager.NETWORK_PROVIDER, LocationManager.GPS_PROVIDER)) {
            try {
                if (manager.isProviderEnabled(provider)) {
                    manager.requestLocationUpdates(provider, 0L, 0f, updates, Looper.getMainLooper())
                    listening = true
                }
            } catch (_: SecurityException) {
                // GPS needs the exact permission before Android 12.
            } catch (_: IllegalArgumentException) {
                // This phone has no such provider.
            }
        }
        if (!listening) {
            finish(null, "off")
            return
        }
        handler.postDelayed(giveUp, TIMEOUT_MS)
    }

    /** A last known location that is young and close enough, if any. */
    @SuppressLint("MissingPermission")
    private fun recent(): Location? = manager.getProviders(true)
        .mapNotNull {
            try {
                manager.getLastKnownLocation(it)
            } catch (_: SecurityException) {
                null
            }
        }
        .filter {
            val age = (SystemClock.elapsedRealtimeNanos() - it.elapsedRealtimeNanos) / 1_000_000
            age <= RECENT_MS && it.hasAccuracy() && it.accuracy <= COARSE_METRES
        }
        .minByOrNull { it.accuracy }

    private fun got(location: Location) {
        if (listener == null) return
        val old = best
        if (old == null || location.accuracy < old.accuracy) best = location
        if (location.accuracy <= GOOD_METRES) {
            finish(best, "notFound")
        } else if (old == null) {
            // A short wait for a better one.
            handler.postDelayed(takeBest, BETTER_MS)
        }
    }

    private fun finish(location: Location?, failure: String) {
        handler.removeCallbacks(giveUp)
        handler.removeCallbacks(takeBest)
        listener?.let { manager.removeUpdates(it) }
        listener = null
        best = null
        val results = waiting.toList()
        waiting.clear()
        for (result in results) {
            if (location == null) {
                result.error(failure, null, null)
            } else {
                result.success(
                    mapOf(
                        "latitude" to location.latitude,
                        "longitude" to location.longitude,
                        "altitude" to if (location.hasAltitude()) location.altitude else null,
                    ),
                )
            }
        }
    }

    fun stop() = finish(null, "cancelled")

    private companion object {
        const val REQUEST = 4711
        const val TIMEOUT_MS = 30_000L
        const val BETTER_MS = 4_000L
        const val RECENT_MS = 10 * 60 * 1000L
        const val GOOD_METRES = 100f
        const val COARSE_METRES = 2_000f
    }
}
